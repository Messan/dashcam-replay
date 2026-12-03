package com.okatana.dashcamreplay

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ImageFormat
import android.graphics.Matrix
import android.graphics.Rect
import android.graphics.YuvImage
import android.media.Image
import java.io.ByteArrayOutputStream
import kotlin.math.abs

/**
 * Finds out whether something moved in the image (Watch mode).
 *
 * No AI here, just arithmetic. Each analysed image (2 per second) is shrunk
 * to a grid of [W]×[H] cells, each cell being the average brightness of its
 * pixels. That grid is compared with a *reference* grid: the scene without
 * the visitor. A cell whose brightness differs by more than a threshold has
 * "changed"; if enough cells changed (a share of the watched area), there is
 * motion. It must be seen on 2 analyses in a row, to ignore a single
 * glitch.
 *
 * The reference follows slow changes of the scene (the sun moving, wind):
 * unchanged cells blend into it quickly, changed cells very slowly. So a
 * slow tortoise stays visible against it, even when it stops to eat; one
 * that stays perfectly still for about 5 minutes ends up part of the
 * scene. When most of the image
 * changes at once (a cloud, a light turned on), it is a lighting change,
 * not a visitor: the reference is reset.
 */
class MotionDetector {
    /** 0 = low, 1 = medium, 2 = high. */
    @Volatile var sensitivity = 1

    /**
     * Watched area in the *upright* image (as the user sees it), as
     * fractions 0..1: left, top, right, bottom. Null = the whole image.
     */
    @Volatile var zone: FloatArray? = null

    private var reference: FloatArray? = null
    private var inARow = 0
    private var detected = false

    class Result(
        /** Share of the watched area that changed (0..1). */
        val level: Float,
        /** The level above which it counts as motion. */
        val threshold: Float,
        /** Motion confirmed (2 analyses in a row). */
        val detected: Boolean,
        /** Motion just started (first confirmed analysis). */
        val started: Boolean,
    )

    /**
     * Analyses one camera image. [rotation]: degrees to turn the camera
     * image clockwise to see it upright; [mirrored]: front camera.
     */
    fun analyse(image: Image, rotation: Int, mirrored: Boolean): Result {
        val grid = grid(image)
        val mask = mask(rotation, mirrored)
        val pixelThreshold = PIXEL_THRESHOLDS[sensitivity.coerceIn(0, 2)]
        val areaThreshold = AREA_THRESHOLDS[sensitivity.coerceIn(0, 2)]

        val ref = reference
        if (ref == null) {
            reference = grid
            return Result(0f, areaThreshold, false, false)
        }
        var watched = 0
        var changed = 0
        val isChanged = BooleanArray(grid.size)
        for (i in grid.indices) {
            if (abs(grid[i] - ref[i]) > pixelThreshold) {
                isChanged[i] = true
                if (mask == null || mask[i]) changed++
            }
            if (mask == null || mask[i]) watched++
        }
        val level = if (watched == 0) 0f else changed.toFloat() / watched

        if (level > LIGHTING_CHANGE) {
            // Most of the image changed at once: light, not a visitor.
            reference = grid
            inARow = 0
            detected = false
            return Result(level, areaThreshold, false, false)
        }

        // Follow slow changes of the scene.
        for (i in grid.indices) {
            val a = if (isChanged[i]) SLOW_BLEND else FAST_BLEND
            ref[i] += (grid[i] - ref[i]) * a
        }

        inARow = if (level >= areaThreshold) inARow + 1 else 0
        val was = detected
        detected = inARow >= 2
        return Result(level, areaThreshold, detected, detected && !was)
    }

    /** Forget the reference (camera restarted, zoom changed…). */
    fun reset() {
        reference = null
        inARow = 0
        detected = false
    }

    /** Average brightness of each cell, from the image's Y (luminance) plane. */
    private fun grid(image: Image): FloatArray {
        val w = image.width
        val h = image.height
        val plane = image.planes[0]
        val buffer = plane.buffer
        val rowStride = plane.rowStride
        val pixelStride = plane.pixelStride
        val sums = FloatArray(W * H)
        val counts = IntArray(W * H)
        val row = ByteArray(rowStride)
        // Every other pixel and row is plenty for an average.
        for (y in 0 until h step 2) {
            buffer.position(y * rowStride)
            buffer.get(row, 0, minOf(rowStride, buffer.remaining()))
            val cy = y * H / h
            for (x in 0 until w step 2) {
                val cell = cy * W + x * W / w
                sums[cell] += (row[x * pixelStride].toInt() and 0xFF).toFloat()
                counts[cell]++
            }
        }
        for (i in sums.indices) if (counts[i] > 0) sums[i] /= counts[i]
        return sums
    }

    /** Which cells are inside the watched zone (null = all). */
    private fun mask(rotation: Int, mirrored: Boolean): BooleanArray? {
        val z = zone ?: return null
        val mask = BooleanArray(W * H)
        for (cy in 0 until H) {
            for (cx in 0 until W) {
                // Cell centre in the camera image, 0..1.
                val x = (cx + 0.5f) / W
                val y = (cy + 0.5f) / H
                // Same point in the upright image the user sees.
                var (u, v) = when (((rotation % 360) + 360) % 360) {
                    90 -> Pair(1 - y, x)
                    180 -> Pair(1 - x, 1 - y)
                    270 -> Pair(y, 1 - x)
                    else -> Pair(x, y)
                }
                if (mirrored) u = 1 - u
                mask[cy * W + cx] = u >= z[0] && u <= z[2] && v >= z[1] && v <= z[3]
            }
        }
        return mask
    }

    companion object {
        const val W = 64
        const val H = 48

        /** Brightness difference (0..255) for a cell to count as changed. */
        private val PIXEL_THRESHOLDS = floatArrayOf(30f, 22f, 15f)

        /** Share of the watched area that must change: 2%, 1%, 0.4%. */
        private val AREA_THRESHOLDS = floatArrayOf(0.02f, 0.01f, 0.004f)

        /** Above this share, it's a lighting change. */
        private const val LIGHTING_CHANGE = 0.5f

        private const val FAST_BLEND = 0.1f
        /** 0.2 % per analysis (2/s): a still visitor fades in ~5 minutes. */
        private const val SLOW_BLEND = 0.002f

        /**
         * A small JPEG of [image] (YUV), turned upright: the thumbnail of a
         * detection. Returns null if the image can't be converted.
         */
        fun thumbnail(image: Image, rotation: Int): ByteArray? = try {
            val nv21 = toNv21(image)
            val out = ByteArrayOutputStream()
            YuvImage(nv21, ImageFormat.NV21, image.width, image.height, null)
                .compressToJpeg(Rect(0, 0, image.width, image.height), 85, out)
            // Small (at most 320 pixels wide) and turned upright.
            val bytes = out.toByteArray()
            val bitmap = BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
            val scale = minOf(1f, 320f / bitmap.width)
            val matrix = Matrix().apply {
                postScale(scale, scale)
                postRotate((((rotation % 360) + 360) % 360).toFloat())
            }
            val small = Bitmap.createBitmap(
                bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true,
            )
            val jpeg = ByteArrayOutputStream()
            small.compress(Bitmap.CompressFormat.JPEG, 80, jpeg)
            jpeg.toByteArray()
        } catch (e: Exception) {
            null
        }

        /** YUV_420_888 (3 planes, any strides) → NV21 (Y, then V/U interleaved). */
        private fun toNv21(image: Image): ByteArray {
            val w = image.width
            val h = image.height
            val out = ByteArray(w * h * 3 / 2)
            val (yPlane, uPlane, vPlane) = image.planes
            var pos = 0
            val yBuf = yPlane.buffer
            for (row in 0 until h) {
                for (col in 0 until w) {
                    out[pos++] = yBuf.get(row * yPlane.rowStride + col * yPlane.pixelStride)
                }
            }
            val uBuf = uPlane.buffer
            val vBuf = vPlane.buffer
            for (row in 0 until h / 2) {
                for (col in 0 until w / 2) {
                    out[pos++] = vBuf.get(row * vPlane.rowStride + col * vPlane.pixelStride)
                    out[pos++] = uBuf.get(row * uPlane.rowStride + col * uPlane.pixelStride)
                }
            }
            return out
        }
    }
}
