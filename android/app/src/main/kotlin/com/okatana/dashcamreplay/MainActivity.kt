package com.okatana.dashcamreplay

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * The Android screen hosting the Flutter app.
 *
 * It also opens the "platform channels", the bridge between Dart and this
 * Kotlin code (see lib/recording/native_capture.dart for the Dart side):
 *  - MethodChannel "dashcam/recorder": Dart calls start / zoom / stop here;
 *  - EventChannel "dashcam/recorder/events": Kotlin sends events to Dart
 *    (new segment, screen rotated, error, stopped from the notification).
 *
 * Recording must survive this screen being closed (app in the background),
 * so the recorder lives in [Recording] and is kept running by
 * [RecorderService].
 */
class MainActivity : FlutterActivity() {
    private var permissionCallback: ((Set<String>) -> Unit)? = null

    /**
     * FLUTTER CONCEPT: a Flutter engine that outlives the screen
     * The engine runs the Dart code (and holds the ring buffer). By default
     * it is destroyed with the screen; here it is created once and kept in
     * [FlutterEngineCache], so Dart keeps receiving segments while the app
     * is in the background, and finds everything again when reopened.
     */
    override fun provideFlutterEngine(context: Context): FlutterEngine {
        val cache = FlutterEngineCache.getInstance()
        cache.get(Recording.ENGINE_ID)?.let { return it }
        val engine = FlutterEngine(context.applicationContext) // also registers the plugins
        engine.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint.createDefault())
        cache.put(Recording.ENGINE_ID, engine)
        return engine
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        val app = applicationContext

        EventChannel(messenger, "dashcam/recorder/events").setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, sink: EventChannel.EventSink) {
                    Recording.events = sink
                }

                override fun onCancel(arguments: Any?) {
                    Recording.events = null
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
                    val motion = call.argument<Boolean>("motion") ?: false
                    val sensitivity = call.argument<Number>("sensitivity")?.toInt() ?: 1
                    val zone = zoneArgument(call.argument<List<Number>>("zone"))
                    val ignoreWind = call.argument<Boolean>("ignoreWind") ?: true
                    val wanted = mutableListOf(Manifest.permission.CAMERA)
                    if (audio) wanted += Manifest.permission.RECORD_AUDIO
                    // Android 13+: needed to show the "recording" notification.
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        wanted += Manifest.permission.POST_NOTIFICATIONS
                    }
                    withPermissions(wanted.toTypedArray()) { granted ->
                        if (Manifest.permission.CAMERA !in granted) {
                            result.error("permission", "Camera permission was refused.", null)
                            return@withPermissions
                        }
                        // No microphone permission: record without sound.
                        val withAudio = audio && Manifest.permission.RECORD_AUDIO in granted
                        Recording.recorder?.stop {}
                        val r = GaplessRecorder(
                            app,
                            flutterEngine.renderer,
                            { Recording.displayRotation(app) },
                        ) { event -> Recording.events?.success(event) }
                        Recording.recorder = r
                        r.start(
                            segmentMs,
                            facing,
                            withAudio,
                            lines,
                            motion,
                            sensitivity,
                            zone,
                            ignoreWind,
                            onReady = { info ->
                                // Keep recording when the app leaves the screen.
                                RecorderService.start(app, withAudio)
                                result.success(info)
                            },
                            onError = { message -> result.error("camera", message, null) },
                        )
                    }
                }

                "motionConfig" -> {
                    Recording.recorder?.setMotionConfig(
                        call.argument<Number>("sensitivity")?.toInt() ?: 1,
                        zoneArgument(call.argument<List<Number>>("zone")),
                        call.argument<Boolean>("ignoreWind") ?: true,
                    )
                    result.success(null)
                }

                "notificationStatus" -> {
                    // Text under the notification title ("Watching · 3 visits"),
                    // in the app's language; null = the default text.
                    RecorderService.setStatus(app, call.argument<String>("text"))
                    result.success(null)
                }

                "freeSpace" -> {
                    // Free bytes where clips are stored (the app's own folder).
                    result.success(app.filesDir.usableSpace)
                }

                "zoom" -> {
                    val value = call.argument<Number>("value")?.toFloat() ?: 1f
                    Recording.recorder?.setZoom(value)
                    result.success(null)
                }

                "exportClip" -> {
                    val parts = call.argument<List<Map<String, Any>>>("parts").orEmpty().map {
                        ClipExporter.Part(it["path"] as String, (it["startMs"] as Number).toLong())
                    }
                    val fromMs = call.argument<Number>("fromMs")!!.toLong()
                    val toMs = call.argument<Number>("toMs")!!.toLong()
                    // Android 7-9 need the storage permission to write in Movies.
                    val wanted = if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
                        arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE)
                    } else {
                        emptyArray()
                    }
                    withPermissions(wanted) { granted ->
                        if (wanted.isNotEmpty() && wanted[0] !in granted) {
                            result.error("permission", "Storage permission was refused.", null)
                            return@withPermissions
                        }
                        // Stitching takes a moment: not on the main (UI) thread.
                        Thread {
                            try {
                                val where = ClipExporter(app).export(parts, fromMs, toMs)
                                runOnUiThread { result.success(where) }
                            } catch (e: Exception) {
                                runOnUiThread { result.error("export", e.message ?: e.toString(), null) }
                            }
                        }.start()
                    }
                }

                "stop" -> {
                    Recording.stop(fromNotification = false) { result.success(null) }
                    RecorderService.stopSoon(app)
                }

                else -> result.notImplemented()
            }
        }
    }

    /** [left, top, right, bottom] from Dart, or null for the whole image. */
    private fun zoneArgument(values: List<Number>?): FloatArray? =
        values?.takeIf { it.size == 4 }?.map { it.toFloat() }?.toFloatArray()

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
