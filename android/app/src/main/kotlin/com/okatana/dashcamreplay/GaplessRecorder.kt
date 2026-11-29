package com.okatana.dashcamreplay

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.SurfaceTexture
import android.hardware.camera2.CameraCaptureSession
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraDevice
import android.hardware.camera2.CameraManager
import android.hardware.display.DisplayManager
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.MediaMuxer
import android.os.Bundle
import android.os.Handler
import android.os.HandlerThread
import android.os.Looper
import android.util.Size
import android.view.Surface
import io.flutter.view.TextureRegistry
import java.io.File

/**
 * Gapless dashcam recorder (Phase 2).
 *
 * The camera sends every frame to two places at once:
 *  - the preview, shown in Flutter through a texture;
 *  - a video encoder (MediaCodec, H.264) that runs without ever stopping.
 *
 * The encoded stream is cut into MP4 files ("segments") of about
 * [segmentLengthMs]. A video file can only start with a keyframe (a full
 * image), so near the end of each segment we ask the encoder for one, and
 * switch files exactly on it. Every frame lands in exactly one file: no gap.
 *
 * ```
 * camera ──┬──> preview texture (Flutter)
 *          └──> encoder ──> seg_0.mp4 | seg_1.mp4 | seg_2.mp4 ...
 *                                     ↑ cut on a keyframe
 * ```
 *
 * Threads: setup happens on the main thread; camera and encoder callbacks
 * run on a background thread ([handler]); results go back to Flutter on
 * the main thread.
 */
class GaplessRecorder(
    private val context: Context,
    private val textures: TextureRegistry,
    /** Current screen rotation in degrees (0, 90, 180, 270). */
    private val displayRotation: () -> Int,
    /** Sends an event to Flutter (called on the main thread). */
    private val emit: (Map<String, Any?>) -> Unit,
) {
    private val thread = HandlerThread("GaplessRecorder").apply { start() }
    private val handler = Handler(thread.looper)
    private val main = Handler(Looper.getMainLooper())
    private val outputDir = File(context.cacheDir, "segments")

    private var producer: TextureRegistry.SurfaceProducer? = null
    private var camera: CameraDevice? = null
    private var session: CameraCaptureSession? = null
    private var encoder: MediaCodec? = null
    private var encoderSurface: Surface? = null
    private var sensorOrientation = 90
    private var segmentLengthUs = 5_000_000L
    private var lastRotation = -1

    @Volatile private var stopped = false
    private var ready = false
    private var onStartError: ((String) -> Unit)? = null

    // Current segment. Only touched on the background thread.
    private var format: MediaFormat? = null
    private var muxer: MediaMuxer? = null
    private var track = -1
    private var file: File? = null
    private var firstPts = -1L
    private var lastPts = -1L
    private var syncRequested = false
    private var counter = 0
    private var frameUs = 33_333L

    // Links encoder time (microseconds) to wall-clock time, once, so that
    // segment start times follow each other exactly.
    private var anchorPts = -1L
    private var anchorWallMs = 0L

    /** Opens the camera and starts recording. Call on the main thread. */
    @SuppressLint("MissingPermission") // MainActivity checks it before.
    fun start(
        segmentLengthMs: Long,
        onReady: (Map<String, Any?>) -> Unit,
        onError: (String) -> Unit,
    ) {
        segmentLengthUs = segmentLengthMs * 1000
        onStartError = onError
        try {
            outputDir.mkdirs()
            outputDir.listFiles()?.forEach { it.delete() } // leftovers of a previous run

            val manager = context.getSystemService(CameraManager::class.java)
            val id = manager.cameraIdList.firstOrNull {
                manager.getCameraCharacteristics(it)
                    .get(CameraCharacteristics.LENS_FACING) == CameraCharacteristics.LENS_FACING_BACK
            } ?: manager.cameraIdList.firstOrNull()
                ?: throw IllegalStateException("No camera found on this device.")
            val chars = manager.getCameraCharacteristics(id)
            sensorOrientation = chars.get(CameraCharacteristics.SENSOR_ORIENTATION) ?: 90
            val map = chars.get(CameraCharacteristics.SCALER_STREAM_CONFIGURATION_MAP)
                ?: throw IllegalStateException("Camera has no stream configuration.")
            val size = chooseSize(
                map.getOutputSizes(SurfaceTexture::class.java),
                map.getOutputSizes(MediaCodec::class.java),
            )

            // Encoder: H.264, fed directly by the camera through a Surface.
            val fmt = MediaFormat.createVideoFormat(
                MediaFormat.MIMETYPE_VIDEO_AVC, size.width, size.height,
            ).apply {
                setInteger(
                    MediaFormat.KEY_COLOR_FORMAT,
                    MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface,
                )
                setInteger(MediaFormat.KEY_BIT_RATE, 4_000_000)
                setInteger(MediaFormat.KEY_FRAME_RATE, 30)
                setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1) // a keyframe every second
            }
            val codec = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC)
            codec.setCallback(encoderCallback, handler)
            codec.configure(fmt, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
            val input = codec.createInputSurface()
            codec.start()
            encoder = codec
            encoderSurface = input

            // Preview: a texture Flutter can draw (the `Texture` widget).
            val p = textures.createSurfaceProducer()
            p.setSize(size.width, size.height)
            producer = p
            val preview = p.surface

            val info = mapOf(
                "textureId" to p.id(),
                "width" to size.width,
                "height" to size.height,
                "sensorOrientation" to sensorOrientation,
                "handlesRotation" to p.handlesCropAndRotation(),
                "displayRotation" to displayRotation(),
            )

            context.getSystemService(DisplayManager::class.java)
                .registerDisplayListener(displayListener, main)

            manager.openCamera(id, object : CameraDevice.StateCallback() {
                override fun onOpened(device: CameraDevice) {
                    camera = device
                    if (stopped) {
                        device.close()
                        return
                    }
                    openSession(device, preview, input) {
                        ready = true
                        onStartError = null
                        main.post { onReady(info) }
                    }
                }

                override fun onDisconnected(device: CameraDevice) {
                    device.close()
                    camera = null
                    report("The camera was disconnected (another app may be using it).")
                }

                override fun onError(device: CameraDevice, error: Int) {
                    device.close()
                    camera = null
                    report("Camera error ($error).")
                }
            }, handler)
        } catch (e: Exception) {
            report(e.message ?: e.toString())
        }
    }

    @Suppress("DEPRECATION") // The newer SessionConfiguration API needs Android 9+.
    private fun openSession(
        device: CameraDevice,
        preview: Surface,
        input: Surface,
        onConfigured: () -> Unit,
    ) {
        device.createCaptureSession(
            listOf(preview, input),
            object : CameraCaptureSession.StateCallback() {
                override fun onConfigured(s: CameraCaptureSession) {
                    if (stopped) {
                        s.close()
                        return
                    }
                    session = s
                    val request = device.createCaptureRequest(CameraDevice.TEMPLATE_RECORD).apply {
                        addTarget(preview)
                        addTarget(input)
                    }.build()
                    s.setRepeatingRequest(request, null, handler)
                    onConfigured()
                }

                override fun onConfigureFailed(s: CameraCaptureSession) {
                    report("Could not configure the camera.")
                }
            },
            handler,
        )
    }

    private val encoderCallback = object : MediaCodec.Callback() {
        override fun onInputBufferAvailable(codec: MediaCodec, index: Int) {
            // Not used: the camera feeds the encoder through its Surface.
        }

        override fun onOutputFormatChanged(codec: MediaCodec, f: MediaFormat) {
            format = f
        }

        override fun onOutputBufferAvailable(
            codec: MediaCodec,
            index: Int,
            info: MediaCodec.BufferInfo,
        ) {
            try {
                if (!stopped) writeFrame(codec, index, info)
            } catch (e: Exception) {
                report("Recording failed: ${e.message}")
            } finally {
                try {
                    codec.releaseOutputBuffer(index, false)
                } catch (_: IllegalStateException) {
                    // Encoder already stopped.
                }
            }
        }

        override fun onError(codec: MediaCodec, e: MediaCodec.CodecException) {
            report("Video encoder error: ${e.diagnosticInfo}")
        }
    }

    /** One encoded frame: start/switch segment if needed, then write it. */
    private fun writeFrame(codec: MediaCodec, index: Int, info: MediaCodec.BufferInfo) {
        if (info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG != 0 || info.size == 0) return
        val key = info.flags and MediaCodec.BUFFER_FLAG_KEY_FRAME != 0
        val pts = info.presentationTimeUs

        if (muxer == null) {
            if (!key) return // A file must start with a keyframe.
            if (anchorPts < 0) {
                anchorPts = pts
                anchorWallMs = System.currentTimeMillis()
            }
            openSegment(pts)
        } else {
            val elapsed = pts - firstPts
            if (key && elapsed >= segmentLengthUs - frameUs) {
                // Switch files exactly on this keyframe: it ends the old
                // segment and is the first frame of the new one.
                closeSegment(endPts = pts)
                openSegment(pts)
            } else if (!syncRequested && elapsed >= segmentLengthUs - 2 * frameUs) {
                // Almost time: ask the encoder to make the next frame a keyframe.
                codec.setParameters(Bundle().apply {
                    putInt(MediaCodec.PARAMETER_KEY_REQUEST_SYNC_FRAME, 0)
                })
                syncRequested = true
            }
        }

        if (lastPts in 0 until pts) {
            frameUs = (frameUs * 7 + (pts - lastPts)) / 8 // running average
        }
        val buffer = codec.getOutputBuffer(index) ?: return
        val out = MediaCodec.BufferInfo().apply {
            set(info.offset, info.size, pts - firstPts, info.flags)
        }
        muxer!!.writeSampleData(track, buffer, out)
        lastPts = pts
    }

    private fun openSegment(pts: Long) {
        val f = File(outputDir, "seg_${counter++}.mp4")
        val m = MediaMuxer(f.path, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        // Tells players how to rotate the video to show it upright.
        m.setOrientationHint((sensorOrientation - displayRotation() + 360) % 360)
        track = m.addTrack(format ?: throw IllegalStateException("Encoder format unknown."))
        m.start()
        muxer = m
        file = f
        firstPts = pts
        syncRequested = false
    }

    private fun closeSegment(endPts: Long) {
        val m = muxer ?: return
        val f = file ?: return
        muxer = null
        try {
            m.stop()
        } finally {
            m.release()
        }
        val startMs = anchorWallMs + (firstPts - anchorPts) / 1000
        val durationMs = (endPts - firstPts) / 1000
        send(mapOf(
            "type" to "segment",
            "path" to f.path,
            "startMs" to startMs,
            "durationMs" to durationMs,
        ))
    }

    /** Stops everything; the last, shorter segment is still delivered. */
    fun stop(done: () -> Unit) {
        handler.post {
            stopped = true
            try { session?.close() } catch (_: Exception) {}
            try { camera?.close() } catch (_: Exception) {}
            try {
                if (muxer != null && lastPts >= firstPts) closeSegment(lastPts + frameUs)
            } catch (_: Exception) {}
            try { encoder?.stop() } catch (_: Exception) {}
            try { encoder?.release() } catch (_: Exception) {}
            encoderSurface?.release()
            session = null
            camera = null
            encoder = null
            main.post {
                context.getSystemService(DisplayManager::class.java)
                    .unregisterDisplayListener(displayListener)
                producer?.release()
                producer = null
                thread.quitSafely()
                done()
            }
        }
    }

    /** The screen was rotated: Flutter must turn the preview. */
    private val displayListener = object : DisplayManager.DisplayListener {
        override fun onDisplayAdded(displayId: Int) {}
        override fun onDisplayRemoved(displayId: Int) {}
        override fun onDisplayChanged(displayId: Int) {
            val r = displayRotation()
            if (r != lastRotation) {
                lastRotation = r
                emit(mapOf("type" to "rotation", "degrees" to r))
            }
        }
    }

    /** An error: fails start() if still starting, otherwise tells Flutter. */
    private fun report(message: String) {
        main.post {
            val startError = onStartError
            if (!ready && startError != null) {
                onStartError = null
                startError(message)
            } else if (ready) {
                emit(mapOf("type" to "error", "message" to message))
            }
        }
    }

    private fun send(event: Map<String, Any?>) {
        main.post { emit(event) }
    }

    /** The largest 16:9 size up to 1280x720 supported by both outputs. */
    private fun chooseSize(preview: Array<Size>, encoder: Array<Size>): Size {
        val common = preview.filter { it in encoder }
        val max = 1280 * 720
        fun area(s: Size) = s.width * s.height
        return common.filter { it.width * 9 == it.height * 16 && area(it) <= max }
            .maxByOrNull(::area)
            ?: common.filter { area(it) <= max }.maxByOrNull(::area)
            ?: common.minByOrNull(::area)
            ?: throw IllegalStateException("No usable video size.")
    }
}
