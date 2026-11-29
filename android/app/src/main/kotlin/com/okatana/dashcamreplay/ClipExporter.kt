package com.okatana.dashcamreplay

import android.content.ContentValues
import android.content.Context
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import android.media.MediaScannerConnection
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import java.io.File
import java.nio.ByteBuffer
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Exports a clip (several 5s segment files) as ONE video in the phone's
 * gallery (Movies/Dashcam Replay).
 *
 * ANDROID CONCEPT: MediaExtractor + MediaMuxer
 * The segments are already compressed (H.264 + AAC). An extractor reads
 * their compressed samples one by one, and a muxer writes them into a new
 * MP4, with times shifted so the segments follow each other. Nothing is
 * decoded or re-encoded: fast, and no quality is lost.
 *
 * The video can only start on a keyframe (one per second), so the exported
 * clip starts up to a second before the requested time.
 */
class ClipExporter(private val context: Context) {

    class Part(val path: String, val startMs: Long)

    /**
     * Writes [parts] between [fromMs] and [toMs] (wall-clock times) into
     * the gallery. Returns where it was saved. Runs on the calling thread
     * (call it from a background thread).
     */
    fun export(parts: List<Part>, fromMs: Long, toMs: Long): String {
        require(parts.isNotEmpty()) { "Empty clip." }
        val name = "Dashcam_" +
            SimpleDateFormat("yyyy-MM-dd_HH-mm-ss", Locale.US).format(Date(fromMs)) + ".mp4"
        val temp = File(context.cacheDir, "export_$name")
        try {
            stitch(parts, fromMs, toMs, temp)
            return publish(temp, name)
        } finally {
            temp.delete()
        }
    }

    private fun stitch(parts: List<Part>, fromMs: Long, toMs: Long, out: File) {
        var muxer: MediaMuxer? = null
        // Track layout of the first segment; later segments must match it.
        var videoMime: String? = null
        var width = 0
        var height = 0
        var outVideo = -1
        var outAudio = -1
        var baseUs = -1L // wall-clock time (µs) of the first frame written
        val lastPts = LongArray(2) { -1L }
        val buffer = ByteBuffer.allocate(4 * 1024 * 1024)
        val info = MediaCodec.BufferInfo()

        try {
            for ((index, part) in parts.withIndex()) {
                val extractor = MediaExtractor()
                try {
                    extractor.setDataSource(part.path)
                    var inVideo = -1
                    var inAudio = -1
                    for (t in 0 until extractor.trackCount) {
                        val mime = extractor.getTrackFormat(t).getString(MediaFormat.KEY_MIME) ?: continue
                        if (mime.startsWith("video/") && inVideo < 0) inVideo = t
                        if (mime.startsWith("audio/") && inAudio < 0) inAudio = t
                    }
                    if (inVideo < 0) continue
                    val vf = extractor.getTrackFormat(inVideo)

                    if (muxer == null) {
                        videoMime = vf.getString(MediaFormat.KEY_MIME)
                        width = vf.getInteger(MediaFormat.KEY_WIDTH)
                        height = vf.getInteger(MediaFormat.KEY_HEIGHT)
                        val m = MediaMuxer(out.path, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
                        if (vf.containsKey(MediaFormat.KEY_ROTATION)) {
                            m.setOrientationHint(vf.getInteger(MediaFormat.KEY_ROTATION))
                        }
                        outVideo = m.addTrack(vf)
                        if (inAudio >= 0) outAudio = m.addTrack(extractor.getTrackFormat(inAudio))
                        m.start()
                        muxer = m
                    } else if (vf.getString(MediaFormat.KEY_MIME) != videoMime ||
                        vf.getInteger(MediaFormat.KEY_WIDTH) != width ||
                        vf.getInteger(MediaFormat.KEY_HEIGHT) != height
                    ) {
                        continue // Recorded with other settings (camera/quality changed): skip.
                    }

                    val partUs = part.startMs * 1000
                    extractor.selectTrack(inVideo)
                    val withAudio = inAudio >= 0 && outAudio >= 0
                    if (withAudio) extractor.selectTrack(inAudio)
                    if (index == 0 && fromMs * 1000 > partUs) {
                        // Start at the keyframe just before the requested time.
                        extractor.seekTo(fromMs * 1000 - partUs, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)
                    }

                    while (true) {
                        val track = extractor.sampleTrackIndex
                        if (track < 0) break
                        val size = extractor.readSampleData(buffer, 0)
                        if (size < 0) break
                        val wallUs = partUs + extractor.sampleTime
                        if (wallUs >= toMs * 1000) {
                            if (track == inVideo) break
                            extractor.advance()
                            continue
                        }
                        val isVideo = track == inVideo
                        val key = extractor.sampleFlags and MediaExtractor.SAMPLE_FLAG_SYNC != 0
                        if (baseUs < 0) {
                            // The file must start with a video keyframe.
                            if (!isVideo || !key) {
                                extractor.advance()
                                continue
                            }
                            baseUs = wallUs
                        }
                        if (wallUs < baseUs) {
                            extractor.advance()
                            continue
                        }
                        val slot = if (isVideo) 0 else 1
                        var pts = wallUs - baseUs
                        if (pts <= lastPts[slot]) pts = lastPts[slot] + 1 // keep times increasing
                        lastPts[slot] = pts
                        info.set(0, size, pts, if (key) MediaCodec.BUFFER_FLAG_KEY_FRAME else 0)
                        muxer!!.writeSampleData(if (isVideo) outVideo else outAudio, buffer, info)
                        extractor.advance()
                    }
                } finally {
                    extractor.release()
                }
            }
            if (muxer == null || baseUs < 0) throw IllegalStateException("No video in this clip.")
            muxer.stop()
        } finally {
            try { muxer?.release() } catch (_: Exception) {}
        }
    }

    /** Copies the finished file into the gallery. */
    private fun publish(file: File, name: String): String {
        val folder = "Dashcam Replay"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            // Android 10+: MediaStore, no permission needed for our own files.
            val resolver = context.contentResolver
            val values = ContentValues().apply {
                put(MediaStore.Video.Media.DISPLAY_NAME, name)
                put(MediaStore.Video.Media.MIME_TYPE, "video/mp4")
                put(MediaStore.Video.Media.RELATIVE_PATH, "${Environment.DIRECTORY_MOVIES}/$folder")
                put(MediaStore.Video.Media.IS_PENDING, 1) // hidden until complete
            }
            val uri = resolver.insert(MediaStore.Video.Media.EXTERNAL_CONTENT_URI, values)
                ?: throw IllegalStateException("The gallery refused the video.")
            try {
                resolver.openOutputStream(uri)!!.use { output ->
                    file.inputStream().use { it.copyTo(output) }
                }
                values.clear()
                values.put(MediaStore.Video.Media.IS_PENDING, 0)
                resolver.update(uri, values, null, null)
            } catch (e: Exception) {
                resolver.delete(uri, null, null)
                throw e
            }
        } else {
            // Android 7–9: a file in the public Movies folder (storage
            // permission asked by MainActivity), then announced to the gallery.
            @Suppress("DEPRECATION")
            val dir = File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_MOVIES), folder)
            dir.mkdirs()
            val dest = File(dir, name)
            file.copyTo(dest, overwrite = true)
            MediaScannerConnection.scanFile(context, arrayOf(dest.path), arrayOf("video/mp4"), null)
        }
        return "Movies/$folder/$name"
    }
}
