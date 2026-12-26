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
        private const val SECURE_STORE_CHANNEL = "com.mochi.fitsleep/secure_store"
        private const val AUTH_LINKS_METHOD_CHANNEL = "com.mochi.fitsleep/auth_links"
        private const val AUTH_LINKS_EVENT_CHANNEL = "com.mochi.fitsleep/auth_links/events"
        private const val AUTH_LINK_SCHEME = "mochifitsleep"
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private var audioService: SleepAudioService? = null
    private var serviceBound: Boolean = false
    private var eventSink: EventChannel.EventSink? = null
    private var authLinkEventSink: EventChannel.EventSink? = null
    private var pendingInitialAuthLink: String? = null
    private val secureStore by lazy { AndroidSecureStoreHelper(applicationContext) }
    private val pendingBindCallbacks = mutableListOf<(SleepAudioService?) -> Unit>()
    private var pendingStartGeneration: Int? = null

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
        captureAuthLinkIntent(intent)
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

        MethodChannel(messenger, SECURE_STORE_CHANNEL).setMethodCallHandler { call, result ->
            handleSecureStoreCall(call, result)
        }

        EventChannel(messenger, AUTH_LINKS_EVENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    authLinkEventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    authLinkEventSink = null
                }
            }
        )

        MethodChannel(messenger, AUTH_LINKS_METHOD_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialLink" -> {
                    val link = pendingInitialAuthLink
                    pendingInitialAuthLink = null
                    result.success(link)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        captureAuthLinkIntent(intent)
    }

    private fun captureAuthLinkIntent(incoming: Intent?) {
        val uri = incoming?.data ?: return
        if (!AUTH_LINK_SCHEME.equals(uri.scheme, ignoreCase = true)) {
            return
        }
        val uriString = uri.toString()
        val sink = authLinkEventSink
        if (sink != null) {
            mainHandler.post { sink.success(uriString) }
        } else {
            pendingInitialAuthLink = uriString
        }
    }

    private fun handleSecureStoreCall(call: MethodCall, result: MethodChannel.Result) {
        val key = call.argument<String>("key")
        if (key.isNullOrBlank()) {
            result.error("INVALID_KEY", "Secure store key must be non-empty", null)
            return
        }
        try {
            when (call.method) {
                "read" -> result.success(secureStore.read(key))
                "write" -> {
                    val value = call.argument<String>("value")
                    if (value == null) {
                        result.error("INVALID_VALUE", "Secure store value must be non-null", null)
                        return
                    }
                    secureStore.write(key, value)
                    result.success(null)
                }
                "delete" -> {
                    secureStore.delete(key)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (exc: Exception) {
            result.error("SECURE_STORE_ERROR", exc.message ?: "Secure store operation failed", null)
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

                pendingStartGeneration = generation
                withService { svc ->
                    // Binding is asynchronous. Cancelled or replaced requests
                    // must never start sound when the service finally connects.
                    if (pendingStartGeneration != generation) {
                        result.success(mapOf("accepted" to false, "kind" to "device"))
                        return@withService
                    }
                    pendingStartGeneration = null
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
                if (generation >= (pendingStartGeneration ?: 0)) {
                    pendingStartGeneration = null
                }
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
        pendingStartGeneration = null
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
