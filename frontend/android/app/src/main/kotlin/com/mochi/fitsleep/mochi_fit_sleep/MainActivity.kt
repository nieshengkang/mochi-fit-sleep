package com.mochi.fitsleep.mochi_fit_sleep

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.ServiceConnection
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity(), SleepAudioService.EventListener {

    companion object {
        private const val METHOD_CHANNEL = "com.mochi.fitsleep/sleep_audio"
        private const val EVENT_CHANNEL = "com.mochi.fitsleep/sleep_audio/events"
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private var audioService: SleepAudioService? = null
    private var serviceBound: Boolean = false
    private var eventSink: EventChannel.EventSink? = null
    private val pendingBindCallbacks = mutableListOf<(SleepAudioService?) -> Unit>()

    private val serviceConnection = object : ServiceConnection {
        override fun onServiceConnected(name: ComponentName?, binder: IBinder?) {
            val local = binder as? SleepAudioService.LocalBinder
            val svc = local?.service()
            audioService = svc
            svc?.setEventListener(this@MainActivity)
            serviceBound = svc != null
            val callbacks = ArrayList(pendingBindCallbacks)
            pendingBindCallbacks.clear()
            callbacks.forEach { it(svc) }
        }

        override fun onServiceDisconnected(name: ComponentName?) {
            audioService?.setEventListener(null)
            audioService = null
            serviceBound = false
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        EventChannel(messenger, EVENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                }
            }
        )

        MethodChannel(messenger, METHOD_CHANNEL).setMethodCallHandler { call, result ->
            handleMethodCall(call, result)
        }
    }

    private fun handleMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "queryCapabilities" -> {
                withService { svc ->
                    result.success(
                        mapOf(
                            "supported" to (svc != null),
                            "supportsBackgroundAttempt" to true,
                            "notificationsDenied" to (svc?.areNotificationsDenied() ?: false),
                            "platform" to "android"
                        )
                    )
                }
            }
            "startOrResume" -> {
                val generation = (call.argument<Number>("generation")?.toInt()) ?: 0
                val title = call.argument<String>("title") ?: "雨声与猫呼噜"
                val offsetMs = call.argument<Number>("offsetMs")?.toLong() ?: 0L
                val totalMs = call.argument<Number>("totalMs")?.toLong() ?: (1800L * 1000L)
                val fadeOutMs = call.argument<Number>("fadeOutMs")?.toLong() ?: 15000L
                val isResume = call.argument<Boolean>("isResume") ?: false

                withService { svc ->
                    if (svc == null) {
                        result.success(
                            mapOf(
                                "accepted" to false,
                                "playedMs" to offsetMs.toInt(),
                                "kind" to "device",
                                "message" to "音频服务暂不可用，点播放重试"
                            )
                        )
                    } else {
                        val ack = svc.startOrResume(
                            generation = generation,
                            title = title,
                            offsetMs = offsetMs,
                            totalMs = totalMs,
                            fadeOutMs = fadeOutMs,
                            isResume = isResume
                        )
                        result.success(ack)
                    }
                }
            }
            "pause" -> {
                val generation = (call.argument<Number>("generation")?.toInt()) ?: 0
                audioService?.pause(generation)
                result.success(null)
            }
            "stop" -> {
                val generation = (call.argument<Number>("generation")?.toInt()) ?: 0
                audioService?.stop(generation)
                result.success(null)
            }
            "currentPlayedMs" -> {
                result.success(audioService?.currentPlayedMs()?.toInt())
            }
            else -> result.notImplemented()
        }
    }

    private fun withService(callback: (SleepAudioService?) -> Unit) {
        val existing = audioService
        if (existing != null) {
            callback(existing)
            return
        }
        pendingBindCallbacks.add(callback)
        val intent = Intent(this, SleepAudioService::class.java)
        val bound = bindService(intent, serviceConnection, Context.BIND_AUTO_CREATE)
        if (!bound) {
            val callbacks = ArrayList(pendingBindCallbacks)
            pendingBindCallbacks.clear()
            callbacks.forEach { it(null) }
        }
    }

    override fun onAudioEvent(event: Map<String, Any?>) {
        mainHandler.post {
            eventSink?.success(event)
        }
    }

    override fun onDestroy() {
        audioService?.setEventListener(null)
        if (serviceBound) {
            try {
                unbindService(serviceConnection)
            } catch (_: IllegalArgumentException) {
                // Ignore if already unbound.
            }
            serviceBound = false
        }
        audioService = null
        super.onDestroy()
    }
}
