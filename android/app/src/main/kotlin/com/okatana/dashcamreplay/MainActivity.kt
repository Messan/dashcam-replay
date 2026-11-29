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
    private var permissionCallback: ((Boolean) -> Unit)? = null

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
                    withCameraPermission { granted ->
                        if (!granted) {
                            result.error("permission", "Camera permission was refused.", null)
                            return@withCameraPermission
                        }
                        recorder?.stop {}
                        val r = GaplessRecorder(
                            this,
                            flutterEngine.renderer,
                            ::displayRotationDegrees,
                        ) { event -> events?.success(event) }
                        recorder = r
                        r.start(
                            segmentMs,
                            onReady = { info -> result.success(info) },
                            onError = { message -> result.error("camera", message, null) },
                        )
                    }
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

    /** Asks for the camera permission if needed (the system dialog). */
    private fun withCameraPermission(then: (Boolean) -> Unit) {
        if (checkSelfPermission(Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED) {
            then(true)
            return
        }
        permissionCallback = then
        requestPermissions(arrayOf(Manifest.permission.CAMERA), CAMERA_REQUEST)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == CAMERA_REQUEST) {
            val callback = permissionCallback
            permissionCallback = null
            callback?.invoke(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
        }
    }

    private companion object {
        const val CAMERA_REQUEST = 42
    }
}
