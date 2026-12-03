package com.okatana.dashcamreplay

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.ImageFormat
import android.graphics.Rect
import android.graphics.SurfaceTexture
import android.os.Build
import android.hardware.camera2.CameraCaptureSession
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraDevice
import android.hardware.camera2.CameraManager
import android.hardware.camera2.CaptureRequest
import android.hardware.display.DisplayManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.ImageReader
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.MediaMuxer
import android.media.MediaRecorder
import android.os.Bundle
import android.os.Handler
import android.os.HandlerThread
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import android.util.Size
import android.view.Surface
import io.flutter.view.TextureRegistry
import java.io.File
import java.nio.ByteBuffer
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import kotlin.math.abs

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
 * Optional sound: the microphone feeds a second encoder (AAC). Its samples
 * wait in a small queue and are written only once the video has reached
 * their time, so that each one lands in the same file as the images
 * filmed at that moment (no sound lost or doubled at a switch).
 *
 * Optional motion detection (Watch mode): a third output, a tiny image
 * stream ([ImageReader], about 320×180), is analysed twice per second by
 * [MotionDetector]; the results go to Flutter as "motion" events. If the
 * phone can't send the camera to three outputs at once, recording goes on
 * without it and Flutter is told ("motionUnavailable").
 *
 * In the background, Flutter releases the preview's surface (nothing is
 * drawn): the camera then feeds only the encoder, and the preview is
 * plugged back in when the app returns. Recording never stops.
 *
 * Threads: setup happens on the main thread; camera and encoder callbacks
 * run on a background thread ([handler]); the microphone is read on its own
 * thread; results go back to Flutter on the main thread.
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
    /** Where the preview is drawn; null while the app is in the background. */
    private var previewSurface: Surface? = null // touched on [handler] only
    private var camera: CameraDevice? = null
    private var session: CameraCaptureSession? = null
    private var encoder: MediaCodec? = null
    private var encoderSurface: Surface? = null
    private var sensorOrientation = 90
    private var segmentLengthUs = 5_000_000L
    private var lastRotation = -1
    private var frontFacing = false

    // Zoom. 1.0 = normal; below 1 = ultra-wide lens (some phones), above 1
    // = closer. The capture request is kept to change the zoom later.
    private var zoomMin = 1f
    private var zoomMax = 1f
    private var zoom = 1f
    private var activeArray: Rect? = null
    private var request: CaptureRequest.Builder? = null

    // Motion detection (Watch mode); null when off.
    private var motionReader: ImageReader? = null
    private var motionThread: HandlerThread? = null
    private val detector = MotionDetector()
    private var lastAnalysisMs = 0L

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
    /** The screen rotated: start a new file (with the new orientation) asap. */
    private var cutRequested = false
    private var counter = 0
    private val runId = System.currentTimeMillis()
    private var frameUs = 33_333L

    // Sound (only when recording with sound).
    private var audioRecord: AudioRecord? = null
    private var audioEncoder: MediaCodec? = null
    private var audioThread: HandlerThread? = null
    private var audioFormat: MediaFormat? = null // touched on [handler] only
    private var audioTrack = -1
    private val pendingAudio = ArrayDeque<AudioSample>() // touched on [handler] only
    private var sampleRate = 48_000
    private var samplesRead = 0L // touched on the audio thread only
    private var audioAnchorUs = -1L
    private var lastAudioInPts = -1L
    /** The clock the camera stamps its frames with, so sound can follow it. */
    private var realtimeClock = false

    private class AudioSample(val pts: Long, val flags: Int, val data: ByteArray)

    // Links encoder time (microseconds) to wall-clock time, once, so that
    // segment start times follow each other exactly.
    private var anchorPts = -1L
    private var anchorWallMs = 0L

    /** Opens the camera and starts recording. Call on the main thread. */
    @SuppressLint("MissingPermission") // MainActivity checks it before.
    fun start(
        segmentLengthMs: Long,
        /** "back" or "front". */
        facing: String,
        /** Also record the microphone (permission already granted). */
        withAudio: Boolean,
        /** 720 or 1080: height of the (landscape) video. */
        lines: Int,
        /** Analyse the image for motion (Watch mode). */
        motion: Boolean,
        /** Motion sensitivity, 0 (low) to 2 (high). */
        sensitivity: Int,
        /** Watched area (left, top, right, bottom, 0..1, upright), or null. */
        zone: FloatArray?,
        /** Wind filter for motion detection. */
        ignoreWind: Boolean,
        onReady: (Map<String, Any?>) -> Unit,
        onError: (String) -> Unit,
    ) {
        segmentLengthUs = segmentLengthMs * 1000
        onStartError = onError
        try {
            outputDir.mkdirs()
            if (!cleanedUp) {
                // Leftovers of a previous run of the app. Only once: when
                // recording restarts (camera switched, sound turned on), the
                // buffer still uses the files already recorded.
                outputDir.listFiles()?.forEach { it.delete() }
                cleanedUp = true
            }

            val manager = context.getSystemService(CameraManager::class.java)
            fun facingOf(id: String) =
                manager.getCameraCharacteristics(id).get(CameraCharacteristics.LENS_FACING)
            val wanted = if (facing == "front") {
                CameraCharacteristics.LENS_FACING_FRONT
            } else {
                CameraCharacteristics.LENS_FACING_BACK
            }
            val id = manager.cameraIdList.firstOrNull { facingOf(it) == wanted }
                ?: manager.cameraIdList.firstOrNull()
                ?: throw IllegalStateException("No camera found on this device.")
            // Which directions exist, so Flutter knows if it can switch.
            val facings = manager.cameraIdList.mapNotNull {
                when (facingOf(it)) {
                    CameraCharacteristics.LENS_FACING_BACK -> "back"
                    CameraCharacteristics.LENS_FACING_FRONT -> "front"
                    else -> null
                }
            }.distinct()
            val chars = manager.getCameraCharacteristics(id)
            frontFacing = chars.get(CameraCharacteristics.LENS_FACING) ==
                CameraCharacteristics.LENS_FACING_FRONT
            sensorOrientation = chars.get(CameraCharacteristics.SENSOR_ORIENTATION) ?: 90
            realtimeClock = chars.get(CameraCharacteristics.SENSOR_INFO_TIMESTAMP_SOURCE) ==
                CameraCharacteristics.SENSOR_INFO_TIMESTAMP_SOURCE_REALTIME
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                // Android 11+: a zoom ratio; on phones with several back
                // lenses it often goes below 1 (the ultra-wide one).
                chars.get(CameraCharacteristics.CONTROL_ZOOM_RATIO_RANGE)?.let {
                    zoomMin = it.lower
                    zoomMax = it.upper
                }
            } else {
                // Older: digital zoom only, by cropping the image.
                zoomMax = chars.get(CameraCharacteristics.SCALER_AVAILABLE_MAX_DIGITAL_ZOOM) ?: 1f
                activeArray = chars.get(CameraCharacteristics.SENSOR_INFO_ACTIVE_ARRAY_SIZE)
            }
            val map = chars.get(CameraCharacteristics.SCALER_STREAM_CONFIGURATION_MAP)
                ?: throw IllegalStateException("Camera has no stream configuration.")
            val size = chooseSize(
                map.getOutputSizes(SurfaceTexture::class.java),
                map.getOutputSizes(MediaCodec::class.java),
                lines,
            )
            Log.i(TAG, "camera $id: ${lines}p requested, recording ${size.width}x${size.height}")

            // Encoder: H.264, fed directly by the camera through a Surface.
            val fmt = MediaFormat.createVideoFormat(
                MediaFormat.MIMETYPE_VIDEO_AVC, size.width, size.height,
            ).apply {
                setInteger(
                    MediaFormat.KEY_COLOR_FORMAT,
                    MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface,
                )
                // 4 Mbit/s in 720p, 8 in 1080p (more pixels need more data).
                setInteger(MediaFormat.KEY_BIT_RATE, if (size.height >= 1080) 8_000_000 else 4_000_000)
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

            val audio = withAudio && startAudio()

            if (motion) {
                detector.sensitivity = sensitivity
                detector.zone = zone
                detector.ignoreWind = ignoreWind
                startMotion(map.getOutputSizes(ImageFormat.YUV_420_888))
            }

            // Preview: a texture Flutter can draw (the `Texture` widget).
            val p = textures.createSurfaceProducer()
            p.setSize(size.width, size.height)
            producer = p
            previewSurface = p.surface
            p.setCallback(surfaceCallback)

            val info = mapOf(
                "textureId" to p.id(),
                "width" to size.width,
                "height" to size.height,
                "sensorOrientation" to sensorOrientation,
                "handlesRotation" to p.handlesCropAndRotation(),
                "displayRotation" to displayRotation(),
                "facing" to if (frontFacing) "front" else "back",
                "facings" to facings,
                "audio" to audio,
                "zoomMin" to zoomMin.toDouble(),
                "zoomMax" to zoomMax.toDouble(),
                "motion" to (motionReader != null),
            )

            lastRotation = displayRotation()
            context.getSystemService(DisplayManager::class.java)
                .registerDisplayListener(displayListener, main)

            manager.openCamera(id, object : CameraDevice.StateCallback() {
                override fun onOpened(device: CameraDevice) {
                    camera = device
                    if (stopped) {
                        device.close()
                        return
                    }
                    openSession(device) {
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

    /**
     * Sends the camera images to the encoder, and to the preview when there
     * is one. Opening a new session replaces the previous one.
     */
    @Suppress("DEPRECATION") // The newer SessionConfiguration API needs Android 9+.
    private fun openSession(device: CameraDevice, onConfigured: () -> Unit = {}) {
        val input = encoderSurface ?: return
        val targets = listOfNotNull(previewSurface, input, motionReader?.surface)
        device.createCaptureSession(
            targets,
            object : CameraCaptureSession.StateCallback() {
                override fun onConfigured(s: CameraCaptureSession) {
                    if (stopped) {
                        s.close()
                        return
                    }
                    session = s
                    val builder = device.createCaptureRequest(CameraDevice.TEMPLATE_RECORD).apply {
                        targets.forEach(::addTarget)
                    }
                    request = builder
                    applyZoom(builder)
                    s.setRepeatingRequest(builder.build(), null, handler)
                    onConfigured()
                }

                override fun onConfigureFailed(s: CameraCaptureSession) {
                    if (motionReader != null) {
                        // Too many outputs for this phone: record without
                        // motion detection rather than not at all.
                        stopMotion()
                        send(mapOf("type" to "motionUnavailable"))
                        openSession(device, onConfigured)
                        return
                    }
                    report("Could not configure the camera.")
                }
            },
            handler,
        )
    }

    /**
     * Flutter tells us when the preview surface goes away (app in the
     * background) and comes back. Called on the main thread.
     */
    private val surfaceCallback = object : TextureRegistry.SurfaceProducer.Callback {
        override fun onSurfaceAvailable() {
            val surface = producer?.surface ?: return
            handler.post {
                if (surface == previewSurface) return@post
                previewSurface = surface
                camera?.let { openSession(it) }
            }
        }

        override fun onSurfaceCleanup() {
            // The surface is released as soon as this returns: stop drawing
            // into it first (wait for the camera thread, briefly), then go
            // on with the encoder alone.
            val done = CountDownLatch(1)
            handler.post {
                previewSurface = null
                try {
                    session?.stopRepeating()
                    session?.abortCaptures()
                } catch (_: Exception) {
                    // Session already closed.
                }
                camera?.let { openSession(it) }
                done.countDown()
            }
            done.await(500, TimeUnit.MILLISECONDS)
        }
    }

    /** Changes the zoom while recording (clamped to what the camera can do). */
    fun setZoom(value: Float) {
        handler.post {
            zoom = value.coerceIn(zoomMin, zoomMax)
            detector.reset() // the scene changed
            val builder = request ?: return@post
            val s = session ?: return@post
            try {
                applyZoom(builder)
                s.setRepeatingRequest(builder.build(), null, handler)
            } catch (e: Exception) {
                report("Could not zoom: " + e.message)
            }
        }
    }

    private fun applyZoom(builder: CaptureRequest.Builder) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            builder.set(CaptureRequest.CONTROL_ZOOM_RATIO, zoom)
        } else {
            val area = activeArray ?: return
            // Keep the centre of the sensor, 1/zoom of its width and height.
            val w = (area.width() / zoom).toInt()
            val h = (area.height() / zoom).toInt()
            val left = area.left + (area.width() - w) / 2
            val top = area.top + (area.height() - h) / 2
            builder.set(CaptureRequest.SCALER_CROP_REGION, Rect(left, top, left + w, top + h))
        }
    }

    /** Changes the motion settings while recording. */
    fun setMotionConfig(sensitivity: Int, zone: FloatArray?, ignoreWind: Boolean) {
        detector.sensitivity = sensitivity
        detector.ignoreWind = ignoreWind
        if (!zone.contentEqualsNullable(detector.zone)) {
            detector.zone = zone
            detector.reset()
        }
    }

    private fun FloatArray?.contentEqualsNullable(other: FloatArray?) =
        if (this == null || other == null) this === other else contentEquals(other)

    /** Creates the small image stream analysed for motion. */
    private fun startMotion(sizes: Array<Size>) {
        // The smallest size at least 320 wide, 16:9 like the video if possible.
        val big = sizes.filter { it.width >= 320 }
        val size = big.filter { it.width * 9 == it.height * 16 }
            .minByOrNull { it.width * it.height }
            ?: big.minByOrNull { it.width * it.height }
            ?: sizes.minByOrNull { it.width * it.height }
            ?: return
        val t = HandlerThread("MotionDetector").apply { start() }
        motionThread = t
        val reader = ImageReader.newInstance(size.width, size.height, ImageFormat.YUV_420_888, 2)
        reader.setOnImageAvailableListener(motionListener, Handler(t.looper))
        motionReader = reader
        detector.reset()
        Log.i(TAG, "motion detection on ${size.width}x${size.height}")
    }

    private fun stopMotion() {
        motionReader?.close()
        motionReader = null
        motionThread?.quitSafely()
        motionThread = null
    }

    /** Every camera image arrives here; 2 per second are analysed. */
    private val motionListener = ImageReader.OnImageAvailableListener { reader ->
        val image = try {
            reader.acquireLatestImage()
        } catch (_: Exception) {
            null
        } ?: return@OnImageAvailableListener
        try {
            val now = SystemClock.elapsedRealtime()
            if (stopped || now - lastAnalysisMs < ANALYSIS_INTERVAL_MS) return@OnImageAvailableListener
            lastAnalysisMs = now
            val rotation = videoRotation()
            val result = detector.analyse(image, rotation, frontFacing)
            val jpeg = if (result.started) MotionDetector.thumbnail(image, rotation) else null
            send(mapOf(
                "type" to "motion",
                "level" to result.level.toDouble(),
                "raw" to result.raw.toDouble(),
                "lighting" to result.lighting,
                "threshold" to result.threshold.toDouble(),
                "detected" to result.detected,
                "jpeg" to jpeg,
            ))
        } catch (e: Exception) {
            Log.w(TAG, "motion analysis failed", e)
        } finally {
            image.close()
        }
    }

    /**
     * Degrees to turn the camera image clockwise to see it upright. A front
     * camera faces the other way, so the phone's rotation counts the other
     * way round.
     */
    private fun videoRotation(): Int {
        val r = if (frontFacing) {
            sensorOrientation + displayRotation()
        } else {
            sensorOrientation - displayRotation() + 360
        }
        return r % 360
    }

    /** Opens the microphone and its AAC encoder; false if impossible. */
    @SuppressLint("MissingPermission") // MainActivity checks it before.
    private fun startAudio(): Boolean {
        val channel = AudioFormat.CHANNEL_IN_MONO
        val pcm = AudioFormat.ENCODING_PCM_16BIT
        sampleRate = listOf(48_000, 44_100).firstOrNull {
            AudioRecord.getMinBufferSize(it, channel, pcm) > 0
        } ?: return false
        var record: AudioRecord? = null
        var codec: MediaCodec? = null
        return try {
            val minBuffer = AudioRecord.getMinBufferSize(sampleRate, channel, pcm)
            // CAMCORDER: the microphone tuned for filming, if the phone has one.
            record = AudioRecord(
                MediaRecorder.AudioSource.CAMCORDER, sampleRate, channel, pcm,
                maxOf(minBuffer * 4, 16_384),
            )
            if (record.state != AudioRecord.STATE_INITIALIZED) {
                throw IllegalStateException("Microphone unavailable.")
            }
            val fmt = MediaFormat.createAudioFormat(
                MediaFormat.MIMETYPE_AUDIO_AAC, sampleRate, 1,
            ).apply {
                setInteger(
                    MediaFormat.KEY_AAC_PROFILE,
                    MediaCodecInfo.CodecProfileLevel.AACObjectLC,
                )
                setInteger(MediaFormat.KEY_BIT_RATE, 96_000)
                setInteger(MediaFormat.KEY_MAX_INPUT_SIZE, 8_192)
            }
            codec = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_AUDIO_AAC)
            val t = HandlerThread("GaplessAudio").apply { start() }
            audioThread = t
            codec.setCallback(audioCallback, Handler(t.looper))
            codec.configure(fmt, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
            audioRecord = record
            record.startRecording()
            codec.start()
            audioEncoder = codec
            true
        } catch (e: Exception) {
            audioRecord = null
            try { codec?.release() } catch (_: Exception) {}
            try { record?.release() } catch (_: Exception) {}
            audioThread?.quitSafely()
            audioThread = null
            false
        }
    }

    /** Microphone time in the camera's clock (microseconds). */
    private fun nowUs() =
        (if (realtimeClock) SystemClock.elapsedRealtimeNanos() else System.nanoTime()) / 1000

    private val audioCallback = object : MediaCodec.Callback() {
        override fun onInputBufferAvailable(codec: MediaCodec, index: Int) {
            try {
                val record = audioRecord ?: return
                val buffer = codec.getInputBuffer(index) ?: return
                // Waits (on this audio thread) until enough sound is captured.
                val bytes = record.read(buffer, minOf(buffer.remaining(), 4_096))
                val n = maxOf(bytes, 0)
                codec.queueInputBuffer(index, 0, n, audioPts(n / 2), 0)
            } catch (_: Exception) {
                // Stopping: the microphone or the encoder is already closed.
            }
        }

        override fun onOutputFormatChanged(codec: MediaCodec, f: MediaFormat) {
            handler.post { audioFormat = f }
        }

        override fun onOutputBufferAvailable(
            codec: MediaCodec,
            index: Int,
            info: MediaCodec.BufferInfo,
        ) {
            try {
                if (info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG == 0 && info.size > 0) {
                    val buffer = codec.getOutputBuffer(index)
                    if (buffer != null) {
                        val data = ByteArray(info.size)
                        buffer.position(info.offset)
                        buffer.get(data)
                        val sample = AudioSample(info.presentationTimeUs, info.flags, data)
                        handler.post { queueAudio(sample) }
                    }
                }
                codec.releaseOutputBuffer(index, false)
            } catch (_: IllegalStateException) {
                // Encoder already stopped.
            }
        }

        override fun onError(codec: MediaCodec, e: MediaCodec.CodecException) {
            report("Sound encoder error: " + e.diagnosticInfo)
        }
    }

    /**
     * Time of the first of [samples] new samples. Counting samples gives
     * smooth timestamps; if the count drifts from the clock (> 100 ms),
     * it is re-aligned.
     */
    private fun audioPts(samples: Int): Long {
        val chunkUs = samples * 1_000_000L / sampleRate
        val captured = nowUs() - chunkUs
        var pts = audioAnchorUs + samplesRead * 1_000_000L / sampleRate
        if (audioAnchorUs < 0 || abs(pts - captured) > 100_000) {
            audioAnchorUs = captured - samplesRead * 1_000_000L / sampleRate
            pts = captured
        }
        if (pts <= lastAudioInPts) pts = lastAudioInPts + 1
        lastAudioInPts = pts
        samplesRead += samples
        return pts
    }

    private fun queueAudio(sample: AudioSample) {
        if (stopped) return
        pendingAudio.addLast(sample)
        // Video stalled? Don't hold more than a few seconds of sound.
        while (pendingAudio.size > 300) pendingAudio.removeFirst()
    }

    /** Writes the waiting sound recorded before [untilPts] into the current file. */
    private fun flushAudio(untilPts: Long) {
        while (pendingAudio.isNotEmpty() && pendingAudio.first().pts < untilPts) {
            val a = pendingAudio.removeFirst()
            val m = muxer ?: continue
            if (audioTrack < 0 || a.pts < firstPts) continue
            val info = MediaCodec.BufferInfo().apply {
                set(0, a.data.size, a.pts - firstPts, a.flags)
            }
            m.writeSampleData(audioTrack, ByteBuffer.wrap(a.data), info)
        }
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
            if (audioEncoder != null && audioFormat == null) return // sound not ready yet
            if (anchorPts < 0) {
                anchorPts = pts
                anchorWallMs = System.currentTimeMillis()
            }
            openSegment(pts)
        } else {
            val elapsed = pts - firstPts
            if (key && (elapsed >= segmentLengthUs - frameUs || cutRequested)) {
                // Switch files exactly on this keyframe: it ends the old
                // segment and is the first frame of the new one.
                flushAudio(pts) // sound before this moment belongs to the old file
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
        flushAudio(pts)
    }

    private fun openSegment(pts: Long) {
        // Unique names, also across restarts of the recorder.
        val f = File(outputDir, "seg_${runId}_${counter++}.mp4")
        val m = MediaMuxer(f.path, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        // Tells players how to rotate the video to show it upright.
        m.setOrientationHint(videoRotation())
        track = m.addTrack(format ?: throw IllegalStateException("Encoder format unknown."))
        audioTrack = audioFormat?.let { m.addTrack(it) } ?: -1
        m.start()
        muxer = m
        file = f
        firstPts = pts
        syncRequested = false
        cutRequested = false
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
                if (muxer != null && lastPts >= firstPts) {
                    flushAudio(lastPts + frameUs)
                    closeSegment(lastPts + frameUs)
                }
            } catch (_: Exception) {}
            val record = audioRecord
            audioRecord = null // the audio thread stops reading
            try { record?.stop() } catch (_: Exception) {}
            try { audioEncoder?.stop() } catch (_: Exception) {}
            try { audioEncoder?.release() } catch (_: Exception) {}
            try { record?.release() } catch (_: Exception) {}
            audioThread?.quitSafely()
            audioEncoder = null
            pendingAudio.clear()
            try { encoder?.stop() } catch (_: Exception) {}
            try { encoder?.release() } catch (_: Exception) {}
            encoderSurface?.release()
            stopMotion()
            session = null
            camera = null
            encoder = null
            request = null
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
                requestCut()
            }
        }
    }

    /**
     * A file's orientation is fixed when it starts. After a rotation, ask
     * for a keyframe now and start a new file on it, so at most a fraction
     * of a second plays sideways (instead of the rest of the 5s file).
     */
    private fun requestCut() {
        handler.post {
            if (stopped || muxer == null) return@post
            cutRequested = true
            try {
                encoder?.setParameters(Bundle().apply {
                    putInt(MediaCodec.PARAMETER_KEY_REQUEST_SYNC_FRAME, 0)
                })
            } catch (_: IllegalStateException) {
                // Encoder stopping.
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

    /** The largest 16:9 size up to [lines] (720 or 1080) supported by both outputs. */
    private fun chooseSize(preview: Array<Size>, encoder: Array<Size>, lines: Int): Size {
        val common = preview.filter { it in encoder }
        val max = (lines * 16 / 9) * lines
        fun area(s: Size) = s.width * s.height
        return common.filter { it.width * 9 == it.height * 16 && area(it) <= max }
            .maxByOrNull(::area)
            ?: common.filter { area(it) <= max }.maxByOrNull(::area)
            ?: common.minByOrNull(::area)
            ?: throw IllegalStateException("No usable video size.")
    }

    private companion object {
        /** True once old segment files were deleted, for this app process. */
        var cleanedUp = false
        const val TAG = "GaplessRecorder"

        /** Motion analysis: 2 images per second. */
        const val ANALYSIS_INTERVAL_MS = 500L
    }
}
