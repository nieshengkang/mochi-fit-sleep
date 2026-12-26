package com.mochi.fitsleep.mochi_fit_sleep

import android.Manifest
import android.app.ForegroundServiceStartNotAllowedException
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.media.MediaMetadata
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.os.Binder
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import kotlin.math.PI
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin

/**
 * Foreground sleep-audio service backed by platform AudioTrack + AudioFocus +
 * MediaSession (zero external Maven dependencies).
 *
 * Uses a compact deterministic synthesized loop strictly as non-commercial
 * technical test audio until licensed pre-mixed tracks are supplied (Q01).
 */
class SleepAudioService : Service() {

    inner class LocalBinder : Binder() {
        fun service(): SleepAudioService = this@SleepAudioService
    }

    interface EventListener {
        fun onAudioEvent(event: Map<String, Any?>)
    }

    companion object {
        private const val CHANNEL_ID = "mochi_sleep_audio"
        private const val NOTIFICATION_ID = 1008
        private const val SAMPLE_RATE = 22050
        private const val LOOP_SECONDS = 6
        private const val CHUNK_FRAMES = 1024
        private const val PROGRESS_INTERVAL_MS = 500L
        private const val DEFAULT_FADE_OUT_MS = 15000L
    }

    private val binder = LocalBinder()
    private val mainHandler = Handler(Looper.getMainLooper())
    private val stateLock = Any()

    @Volatile
    private var eventListener: EventListener? = null

    @Volatile
    private var activeGeneration: Int = 0

    @Volatile
    private var isPlaying: Boolean = false

    @Volatile
    private var stopWorkerFlag: Boolean = false

    private var workerThread: Thread? = null
    private var audioTrack: AudioTrack? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var audioManager: AudioManager? = null
    private var focusRequest: AudioFocusRequest? = null
    private var hasAudioFocus: Boolean = false
    private var noisyReceiverRegistered: Boolean = false
    private var mediaSession: MediaSession? = null

    private var sessionTitle: String = "雨声与猫呼噜"
    private var basePlayedFrames: Long = 0L
    private var targetFrames: Long = 1800L * SAMPLE_RATE
    private var fadeOutFrames: Long = (DEFAULT_FADE_OUT_MS * SAMPLE_RATE) / 1000L
    private var currentSessionFrames: Long = 0L
    private var lastReportedMs: Long = 0L

    private val testLoopPcm: ShortArray by lazy { synthesizeTestLoop() }

    private val focusChangeListener = AudioManager.OnAudioFocusChangeListener { focusChange ->
        when (focusChange) {
            AudioManager.AUDIOFOCUS_LOSS,
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT,
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK -> {
                handleInterruption(
                    reason = "audioFocus",
                    message = "播放已中断，点播放继续"
                )
            }
        }
    }

    private val noisyReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action == AudioManager.ACTION_AUDIO_BECOMING_NOISY) {
                handleInterruption(
                    reason = "routeChanged",
                    message = "耳机已断开，已暂停播放"
                )
            }
        }
    }

    override fun onCreate() {
        super.onCreate()
        audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        ensureNotificationChannel()
        initMediaSession()
    }

    override fun onBind(intent: Intent?): IBinder = binder

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        // Never restart sound silently if the OS recreates this service (C08).
        return START_NOT_STICKY
    }

    fun setEventListener(listener: EventListener?) {
        eventListener = listener
    }

    fun areNotificationsDenied(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
                PackageManager.PERMISSION_GRANTED
        } else {
            false
        }
    }

    fun currentPlayedMs(): Long {
        synchronized(stateLock) {
            if (isPlaying) updateFramesLocked()
            return framesToMs(currentSessionFrames.coerceIn(0L, targetFrames))
        }
    }

    fun startOrResume(
        generation: Int,
        title: String,
        offsetMs: Long,
        totalMs: Long,
        fadeOutMs: Long,
        isResume: Boolean
    ): Map<String, Any?> {
        stopPlaybackInternal(releaseService = false)

        val safeTotalMs = max(1000L, totalMs)
        val safeOffsetMs = offsetMs.coerceIn(0L, safeTotalMs)
        val safeFadeMs = fadeOutMs.coerceIn(0L, safeTotalMs)

        synchronized(stateLock) {
            activeGeneration = generation
            sessionTitle = title
            targetFrames = (safeTotalMs * SAMPLE_RATE) / 1000L
            fadeOutFrames = (safeFadeMs * SAMPLE_RATE) / 1000L
            basePlayedFrames = (safeOffsetMs * SAMPLE_RATE) / 1000L
            currentSessionFrames = basePlayedFrames
            lastReportedMs = safeOffsetMs
        }

        val notifDenied = areNotificationsDenied()
        if (notifDenied) {
            emitEvent(
                mapOf(
                    "type" to "notificationPermissionStatus",
                    "generation" to generation,
                    "notificationsDenied" to true
                )
            )
        }

        if (!requestAudioFocus()) {
            return mapOf(
                "accepted" to false,
                "playedMs" to safeOffsetMs.toInt(),
                "kind" to "device",
                "message" to "未能获取音频焦点，请稍后重试"
            )
        }

        try {
            startForegroundSafely(buildNotification(isPlaying = true))
        } catch (exc: Exception) {
            abandonAudioFocus()
            val message = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                exc is ForegroundServiceStartNotAllowedException
            ) {
                "系统限制后台启动播放，请回到应用后重试"
            } else {
                "未能启动播放服务，点播放重试"
            }
            return mapOf(
                "accepted" to false,
                "playedMs" to safeOffsetMs.toInt(),
                "kind" to "device",
                "message" to message
            )
        }

        val track = createAudioTrack()
        if (track == null) {
            stopForegroundCompat()
            abandonAudioFocus()
            return mapOf(
                "accepted" to false,
                "playedMs" to safeOffsetMs.toInt(),
                "kind" to "device",
                "message" to "音频设备初始化失败，点播放重试"
            )
        }

        synchronized(stateLock) {
            audioTrack = track
            stopWorkerFlag = false
            isPlaying = true
        }

        registerNoisyReceiver()
        acquireWakeLock()
        updateMediaSession(isPlayingNow = true)

        try {
            track.play()
        } catch (_: IllegalStateException) {
            stopPlaybackInternal(releaseService = true)
            return mapOf(
                "accepted" to false,
                "playedMs" to safeOffsetMs.toInt(),
                "kind" to "device",
                "message" to "音频未能播放，点播放重试"
            )
        }

        startWorkerThread(generation, track, basePlayedFrames, targetFrames, fadeOutFrames)
        emitEvent(
            mapOf(
                "type" to "started",
                "generation" to generation,
                "playedMs" to safeOffsetMs.toInt()
            )
        )

        return mapOf(
            "accepted" to true,
            "playedMs" to safeOffsetMs.toInt()
        )
    }

    fun pause(generation: Int) {
        val reportedMs: Long
        val gen: Int
        synchronized(stateLock) {
            if (generation < activeGeneration) {
                return
            }
            gen = activeGeneration
            updateFramesLocked()
            reportedMs = framesToMs(currentSessionFrames.coerceIn(0L, targetFrames))
            lastReportedMs = reportedMs
        }
        stopPlaybackInternal(releaseService = false)
        updateMediaSession(isPlayingNow = false)
        updateNotification(isPlaying = false)
        emitEvent(
            mapOf(
                "type" to "paused",
                "generation" to gen,
                "playedMs" to reportedMs.toInt(),
                "reason" to "user"
            )
        )
    }

    fun stop(generation: Int) {
        synchronized(stateLock) {
            if (generation < activeGeneration) {
                return
            }
            activeGeneration = generation
        }
        stopPlaybackInternal(releaseService = true)
        updateMediaSession(isPlayingNow = false)
    }

    private fun handleInterruption(reason: String, message: String) {
        val gen: Int
        val reportedMs: Long
        synchronized(stateLock) {
            if (!isPlaying) {
                return
            }
            gen = activeGeneration
            updateFramesLocked()
            reportedMs = framesToMs(currentSessionFrames.coerceIn(0L, targetFrames))
            lastReportedMs = reportedMs
        }
        stopPlaybackInternal(releaseService = false)
        updateMediaSession(isPlayingNow = false)
        updateNotification(isPlaying = false)
        emitEvent(
            mapOf(
                "type" to "interrupted",
                "generation" to gen,
                "playedMs" to reportedMs.toInt(),
                "reason" to reason,
                "message" to message
            )
        )
    }

    private fun startWorkerThread(
        generation: Int,
        track: AudioTrack,
        initialFrames: Long,
        goalFrames: Long,
        fadeFrames: Long
    ) {
        val thread = Thread({
            val loopLen = testLoopPcm.size
            val chunk = ShortArray(CHUNK_FRAMES)
            var writtenFrames = initialFrames
            var loopCursor = (initialFrames % loopLen).toInt()
            var lastProgressEmitAt = System.nanoTime()

            try {
                while (!stopWorkerFlag && generation == activeGeneration) {
                    val remaining = goalFrames - writtenFrames
                    if (remaining <= 0L) {
                        break
                    }
                    val count = min(CHUNK_FRAMES.toLong(), remaining).toInt()
                    for (i in 0 until count) {
                        val frameIndex = writtenFrames + i
                        val framesLeft = goalFrames - frameIndex
                        val gain = if (fadeFrames > 0L && framesLeft <= fadeFrames) {
                            (framesLeft.toDouble() / fadeFrames.toDouble()).coerceIn(0.0, 1.0)
                        } else {
                            1.0
                        }
                        val sample = (testLoopPcm[loopCursor] * gain).toInt()
                        chunk[i] = sample.coerceIn(Short.MIN_VALUE.toInt(), Short.MAX_VALUE.toInt()).toShort()
                        loopCursor += 1
                        if (loopCursor >= loopLen) {
                            loopCursor = 0
                        }
                    }

                    val written = track.write(chunk, 0, count)
                    if (written < 0) {
                        reportPlaybackFailure(generation, track)
                        return@Thread
                    }
                    // A short write leaves the remainder for the next chunk.
                    if (written < count) {
                        loopCursor = ((writtenFrames + written) % loopLen).toInt()
                    }
                    if (written == 0) {
                        Thread.sleep(10L)
                        continue
                    }
                    writtenFrames += written

                    val playedMsNow: Long
                    synchronized(stateLock) {
                        updateFramesLocked(track, writtenFrames)
                        playedMsNow = framesToMs(currentSessionFrames.coerceIn(0L, goalFrames))
                        lastReportedMs = playedMsNow
                    }

                    val nowNs = System.nanoTime()
                    if ((nowNs - lastProgressEmitAt) >= PROGRESS_INTERVAL_MS * 1_000_000L) {
                        lastProgressEmitAt = nowNs
                        emitEvent(
                            mapOf(
                                "type" to "progress",
                                "generation" to generation,
                                "playedMs" to playedMsNow.toInt(),
                                "buffering" to false
                            )
                        )
                    }
                }

                // Wait briefly for buffered hardware frames to drain cleanly on completion.
                if (!stopWorkerFlag && generation == activeGeneration) {
                    val goalMs = framesToMs(goalFrames)
                    val drainDeadlineNs = System.nanoTime() + 3_000_000_000L
                    while (!stopWorkerFlag && generation == activeGeneration && System.nanoTime() < drainDeadlineNs) {
                        val playedFramesNow: Long
                        synchronized(stateLock) {
                            updateFramesLocked(track, writtenFrames)
                            playedFramesNow = currentSessionFrames
                        }
                        if (playedFramesNow >= goalFrames) {
                            break
                        }
                        Thread.sleep(60L)
                    }
                    if (!stopWorkerFlag && generation == activeGeneration) {
                        // Draining timed out? Written PCM is not proof of playback.
                        if (currentPlayedMs() < goalMs) {
                            reportPlaybackFailure(generation, track)
                            return@Thread
                        }
                        mainHandler.post {
                            if (generation == activeGeneration && isPlaying && audioTrack === track) {
                                stopPlaybackInternal(releaseService = true)
                                updateMediaSession(isPlayingNow = false)
                                emitEvent(
                                    mapOf(
                                        "type" to "completed",
                                        "generation" to generation,
                                        "playedMs" to goalMs.toInt()
                                    )
                                )
                            }
                        }
                    }
                }
            } catch (_: InterruptedException) {
                // Expected on pause/stop.
            } catch (_: Exception) {
                reportPlaybackFailure(generation, track)
            }
        }, "mochi-sleep-audio-$generation")
        thread.isDaemon = true
        synchronized(stateLock) {
            workerThread = thread
        }
        thread.start()
    }

    private fun reportPlaybackFailure(generation: Int, track: AudioTrack) {
        mainHandler.post {
            if (generation != activeGeneration || !isPlaying || audioTrack !== track) return@post
            val confirmedMs = synchronized(stateLock) { framesToMs(currentSessionFrames) }
            stopPlaybackInternal(releaseService = true)
            updateMediaSession(isPlayingNow = false)
            emitEvent(
                mapOf(
                    "type" to "failed",
                    "generation" to generation,
                    "playedMs" to confirmedMs.toInt(),
                    "kind" to "device",
                    "message" to "音频播放中断，点播放重试"
                )
            )
        }
    }

    private fun updateFramesLocked(track: AudioTrack? = audioTrack, writtenCap: Long? = null) {
        if (track == null || track !== audioTrack) {
            return
        }
        val headUnsigned = track.playbackHeadPosition.toLong() and 0xFFFFFFFFL
        val computed = basePlayedFrames + headUnsigned
        val capped = if (writtenCap != null) min(computed, writtenCap) else computed
        currentSessionFrames = max(currentSessionFrames, capped.coerceIn(0L, targetFrames))
    }

    private fun stopPlaybackInternal(releaseService: Boolean) {
        val threadToJoin: Thread?
        val trackToRelease: AudioTrack?
        synchronized(stateLock) {
            stopWorkerFlag = true
            isPlaying = false
            threadToJoin = workerThread
            workerThread = null
            trackToRelease = audioTrack
            audioTrack = null
        }

        // Silence immediately on route loss and unblock any ongoing write.
        try {
            trackToRelease?.pause()
        } catch (_: IllegalStateException) {
            // Already stopped.
        }
        threadToJoin?.interrupt()
        if (threadToJoin != null && threadToJoin != Thread.currentThread()) {
            try {
                threadToJoin.join(300L)
            } catch (_: InterruptedException) {
                // Ignore interruption during teardown.
            }
        }

        if (trackToRelease != null) {
            try {
                trackToRelease.flush()
                trackToRelease.stop()
            } catch (_: IllegalStateException) {
                // Ignore if already stopped.
            } finally {
                trackToRelease.release()
            }
        }

        unregisterNoisyReceiver()
        releaseWakeLock()
        abandonAudioFocus()

        if (releaseService) {
            stopForegroundCompat()
            stopSelf()
        }
    }

    private fun createAudioTrack(): AudioTrack? {
        return try {
            val minBuf = AudioTrack.getMinBufferSize(
                SAMPLE_RATE,
                AudioFormat.CHANNEL_OUT_MONO,
                AudioFormat.ENCODING_PCM_16BIT
            )
            val bufferSize = max(minBuf, CHUNK_FRAMES * 8)
            val attrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_MEDIA)
                .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                .build()
            val format = AudioFormat.Builder()
                .setSampleRate(SAMPLE_RATE)
                .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                .build()
            AudioTrack.Builder()
                .setAudioAttributes(attrs)
                .setAudioFormat(format)
                .setBufferSizeInBytes(bufferSize)
                .setTransferMode(AudioTrack.MODE_STREAM)
                .build()
        } catch (_: Exception) {
            null
        }
    }

    private fun requestAudioFocus(): Boolean {
        val manager = audioManager ?: return false
        val result = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val attrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_MEDIA)
                .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                .build()
            val req = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
                .setAudioAttributes(attrs)
                .setOnAudioFocusChangeListener(focusChangeListener, mainHandler)
                .build()
            focusRequest = req
            manager.requestAudioFocus(req)
        } else {
            @Suppress("DEPRECATION")
            manager.requestAudioFocus(
                focusChangeListener,
                AudioManager.STREAM_MUSIC,
                AudioManager.AUDIOFOCUS_GAIN
            )
        }
        hasAudioFocus = result == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        return hasAudioFocus
    }

    private fun abandonAudioFocus() {
        if (!hasAudioFocus) {
            return
        }
        val manager = audioManager ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            focusRequest?.let { manager.abandonAudioFocusRequest(it) }
        } else {
            @Suppress("DEPRECATION")
            manager.abandonAudioFocus(focusChangeListener)
        }
        hasAudioFocus = false
    }

    private fun registerNoisyReceiver() {
        if (noisyReceiverRegistered) {
            return
        }
        val filter = IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(noisyReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            @Suppress("DEPRECATION")
            registerReceiver(noisyReceiver, filter)
        }
        noisyReceiverRegistered = true
    }

    private fun unregisterNoisyReceiver() {
        if (!noisyReceiverRegistered) {
            return
        }
        try {
            unregisterReceiver(noisyReceiver)
        } catch (_: IllegalArgumentException) {
            // Already unregistered.
        }
        noisyReceiverRegistered = false
    }

    private fun acquireWakeLock() {
        if (wakeLock?.isHeld == true) {
            return
        }
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        val lock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "mochi:SleepAudioWakeLock")
        lock.setReferenceCounted(false)
        lock.acquire(65L * 60L * 1000L)
        wakeLock = lock
    }

    private fun releaseWakeLock() {
        wakeLock?.let {
            if (it.isHeld) {
                it.release()
            }
        }
        wakeLock = null
    }

    private fun initMediaSession() {
        val session = MediaSession(this, "MochiSleepAudioSession")
        session.setCallback(object : MediaSession.Callback() {
            override fun onPlay() {
                emitEvent(mapOf("type" to "remoteCommand", "generation" to activeGeneration, "command" to "play"))
            }

            override fun onPause() {
                emitEvent(mapOf("type" to "remoteCommand", "generation" to activeGeneration, "command" to "pause"))
            }

            override fun onStop() {
                emitEvent(mapOf("type" to "remoteCommand", "generation" to activeGeneration, "command" to "stop"))
            }
        })
        session.isActive = true
        mediaSession = session
    }

    private fun updateMediaSession(isPlayingNow: Boolean) {
        val session = mediaSession ?: return
        val metadata = MediaMetadata.Builder()
            .putString(MediaMetadata.METADATA_KEY_TITLE, sessionTitle)
            .putString(MediaMetadata.METADATA_KEY_ARTIST, "煤球运动睡眠助手（测试音轨）")
            .build()
        session.setMetadata(metadata)

        val actions = PlaybackState.ACTION_PLAY or
            PlaybackState.ACTION_PAUSE or
            PlaybackState.ACTION_STOP or
            PlaybackState.ACTION_PLAY_PAUSE
        val stateCode = if (isPlayingNow) {
            PlaybackState.STATE_PLAYING
        } else {
            PlaybackState.STATE_PAUSED
        }
        val playbackState = PlaybackState.Builder()
            .setActions(actions) // Intentionally omits ACTION_SEEK_TO (PRD §07).
            .setState(stateCode, currentPlayedMs(), if (isPlayingNow) 1.0f else 0.0f)
            .build()
        session.setPlaybackState(playbackState)
    }

    private fun ensureNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val channel = NotificationChannel(
                CHANNEL_ID,
                "助眠播放",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "控制雨声播放与暂停"
                setSound(null, null)
                enableVibration(false)
            }
            nm.createNotificationChannel(channel)
        }
    }

    private fun buildNotification(isPlaying: Boolean): Notification {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }
        val contentIntent = PendingIntent.getActivity(this, 0, openIntent, pendingFlags)

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        builder
            .setSmallIcon(android.R.drawable.ic_lock_silent_mode_off)
            .setContentTitle(sessionTitle)
            .setContentText(if (isPlaying) "助眠音轨播放中" else "已暂停")
            .setContentIntent(contentIntent)
            .setOngoing(isPlaying)
            .setOnlyAlertOnce(true)
            .setVisibility(Notification.VISIBILITY_PUBLIC)

        mediaSession?.sessionToken?.let { token ->
            builder.setStyle(Notification.MediaStyle().setMediaSession(token))
        }
        return builder.build()
    }

    private fun startForegroundSafely(notification: Notification) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun updateNotification(isPlaying: Boolean) {
        if (areNotificationsDenied()) {
            return
        }
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.notify(NOTIFICATION_ID, buildNotification(isPlaying))
    }

    private fun stopForegroundCompat() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
    }

    private fun framesToMs(frames: Long): Long = (frames * 1000L) / SAMPLE_RATE

    private fun emitEvent(event: Map<String, Any?>) {
        mainHandler.post {
            eventListener?.onAudioEvent(event)
        }
    }

    /**
     * Original deterministic 6-second mono loop synthesizing gentle rain noise
     * and soft breath-modulated warmth (strictly non-commercial test audio).
     */
    private fun synthesizeTestLoop(): ShortArray {
        val total = SAMPLE_RATE * LOOP_SECONDS
        val crossfade = (SAMPLE_RATE * 0.25).toInt()
        val raw = FloatArray(total + crossfade)
        var rng = 0x5A17C3E1.toLong() and 0xFFFFFFFFL
        var smooth1 = 0.0
        var smooth2 = 0.0
        val twoPi = 2.0 * PI

        for (i in raw.indices) {
            rng = (rng * 1664525L + 1013904223L) and 0xFFFFFFFFL
            val white = (rng.toDouble() / 2147483648.0) - 1.0
            smooth1 = 0.94 * smooth1 + 0.06 * white
            smooth2 = 0.85 * smooth2 + 0.15 * smooth1
            val t = i.toDouble() / SAMPLE_RATE
            val breath = 0.55 + 0.45 * sin(twoPi * (1.0 / 3.0) * t)
            val rumble = 0.035 * breath * sin(twoPi * 36.0 * t)
            raw[i] = (0.28 * smooth2 + rumble).toFloat()
        }

        val loop = ShortArray(total)
        for (i in 0 until total) {
            var sample = raw[i]
            if (i < crossfade) {
                val blend = i.toFloat() / crossfade.toFloat()
                sample = raw[total + i] * (1.0f - blend) + raw[i] * blend
            }
            val scaled = (sample * 14000.0f).toInt()
            loop[i] = scaled.coerceIn(Short.MIN_VALUE.toInt(), Short.MAX_VALUE.toInt()).toShort()
        }
        return loop
    }

    override fun onDestroy() {
        stopPlaybackInternal(releaseService = false)
        mediaSession?.release()
        mediaSession = null
        eventListener = null
        super.onDestroy()
    }
}
