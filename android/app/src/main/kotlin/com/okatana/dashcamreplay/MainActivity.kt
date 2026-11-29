package com.okatana.dashcamreplay

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import android.view.Surface
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * The Android screen hosting the Flutter app.
 *
 * It also opens the "platform channels", the bridge between Dart and this
 * Kotlin code (see lib/recording/native_capture.dart for the Dart side):
 *  - MethodChannel "dashcam/recorder": Dart calls start / stop here;
 *  - EventChannel "dashcam/recorder/events": Kotlin sends events to Dart
 *    (new segment, screen rotated, error).
 */
class MainActivity : FlutterActivity() {
    private var recorder: GaplessRecorder? = null
    private var events: EventChannel.EventSink? = null
    private var permissionCallback: ((Set<String>) -> Unit)? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        EventChannel(messenger, "dashcam/recorder/events").setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, sink: EventChannel.EventSink) {
                    events = sink
                }

                override fun onCancel(arguments: Any?) {
                    events = null
                }
            },
        )

        MethodChannel(messenger, "dashcam/recorder").setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    val segmentMs = call.argument<Number>("segmentMs")?.toLong() ?: 5000L
                    val facing = call.argument<String>("facing") ?: "back"
                    val audio = call.argument<Boolean>("audio") ?: false
                    val lines = call.argument<Number>("lines")?.toInt() ?: 720
                    val wanted = if (audio) {
                        arrayOf(Manifest.permission.CAMERA, Manifest.permission.RECORD_AUDIO)
                    } else {
                        arrayOf(Manifest.permission.CAMERA)
                    }
                    withPermissions(wanted) { granted ->
                        if (Manifest.permission.CAMERA !in granted) {
                            result.error("permission", "Camera permission was refused.", null)
                            return@withPermissions
                        }
                        // No microphone permission: record without sound.
                        val withAudio = audio && Manifest.permission.RECORD_AUDIO in granted
                        recorder?.stop {}
                        val r = GaplessRecorder(
                            this,
                            flutterEngine.renderer,
                            ::displayRotationDegrees,
                        ) { event -> events?.success(event) }
                        recorder = r
                        r.start(
                            segmentMs,
                            facing,
                            withAudio,
                            lines,
                            onReady = { info -> result.success(info) },
                            onError = { message -> result.error("camera", message, null) },
                        )
                    }
                }

                "zoom" -> {
                    val value = call.argument<Number>("value")?.toFloat() ?: 1f
                    recorder?.setZoom(value)
                    result.success(null)
                }

                "stop" -> {
                    val r = recorder
                    recorder = null
                    if (r == null) result.success(null) else r.stop { result.success(null) }
                }

                else -> result.notImplemented()
            }
        }
    }

    private fun displayRotationDegrees(): Int {
        val rotation = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            display?.rotation ?: Surface.ROTATION_0
        } else {
            @Suppress("DEPRECATION")
            windowManager.defaultDisplay.rotation
        }
        return when (rotation) {
            Surface.ROTATION_90 -> 90
            Surface.ROTATION_180 -> 180
            Surface.ROTATION_270 -> 270
            else -> 0
        }
    }

    /**
     * Asks for the permissions not granted yet (the system dialog), then
     * calls [then] with the ones granted.
     */
    private fun withPermissions(wanted: Array<String>, then: (Set<String>) -> Unit) {
        val missing = wanted.filter {
            checkSelfPermission(it) != PackageManager.PERMISSION_GRANTED
        }
        if (missing.isEmpty()) {
            then(wanted.toSet())
            return
        }
        permissionCallback = { newlyGranted -> then(wanted.toSet() - missing.toSet() + newlyGranted) }
        requestPermissions(missing.toTypedArray(), PERMISSION_REQUEST)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == PERMISSION_REQUEST) {
            val callback = permissionCallback
            permissionCallback = null
            val granted = permissions.filterIndexed { i, _ ->
                grantResults.getOrNull(i) == PackageManager.PERMISSION_GRANTED
            }.toSet()
            callback?.invoke(granted)
        }
    }

    private companion object {
        const val PERMISSION_REQUEST = 42
    }
}
