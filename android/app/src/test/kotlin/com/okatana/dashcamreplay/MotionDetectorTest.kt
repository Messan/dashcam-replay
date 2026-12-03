package com.okatana.dashcamreplay

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import kotlin.random.Random

/**
 * The motion detector on made-up scenes: a textured background, wind in
 * the grass (bottom half), a waving bush, and a slow "tortoise" (a dark
 * 8×6 block, about 1.6 % of the image, moving one cell every 2 seconds).
 *
 * Run: cd android && ./gradlew :app:testDebugUnitTest
 */
class MotionDetectorTest {
    private val w = MotionDetector.W
    private val h = MotionDetector.H

    /** A fixed textured background (brightness 80..170). */
    private val background = FloatArray(w * h) { i ->
        val x = i % w
        val y = i / w
        80f + ((x * 7 + y * 13) % 90)
    }

    private class Scene(
        val windDensity: Float = 0f,
        val bush: Boolean = false,
        val tortoiseFrom: Int? = null,
    )

    /** The grid of analysis number [n] (2 analyses per second). */
    private fun frame(n: Int, scene: Scene, random: Random): FloatArray {
        val g = background.copyOf()
        // Wind: random cells of the grass flick brighter or darker.
        if (scene.windDensity > 0f) {
            for (i in (h / 2) * w until w * h) {
                if (random.nextFloat() < scene.windDensity) {
                    g[i] += if (random.nextBoolean()) 45f else -45f
                }
            }
        }
        // A bush (10×10 cells) swaying: in, out, in, out every second.
        if (scene.bush && (n / 2) % 2 == 0) {
            for (y in 5 until 15) for (x in 40 until 50) g[y * w + x] += 50f
        }
        // The tortoise walks to the right, one cell every 4 analyses.
        val from = scene.tortoiseFrom
        if (from != null && n >= from) {
            val left = 4 + (n - from) / 4
            for (y in 20 until 26) for (x in left until left + 8) {
                if (x < w) g[y * w + x] = 20f
            }
        }
        return g
    }

    /** Runs [count] analyses; returns the analysis numbers with motion detected. */
    private fun run(
        scene: Scene,
        count: Int,
        ignoreWind: Boolean,
        seed: Int = 1,
    ): List<Int> {
        val detector = MotionDetector().apply {
            sensitivity = 1
            this.ignoreWind = ignoreWind
        }
        val random = Random(seed)
        return (0 until count).filter { n ->
            detector.analyseGrid(frame(n, scene, random), 0, false).detected
        }
    }

    @Test
    fun windInTheGrassIsIgnored() {
        for (seed in 1..5) {
            val hits = run(Scene(windDensity = 0.12f), 240, ignoreWind = true, seed = seed)
            assertTrue("seed $seed: detected at $hits", hits.isEmpty())
        }
    }

    @Test
    fun withoutTheFilterWindTriggers() {
        val hits = run(Scene(windDensity = 0.12f), 240, ignoreWind = false)
        assertTrue(hits.isNotEmpty())
    }

    @Test
    fun aSwayingBushIsIgnoredOnceItsFlickerIsKnown() {
        // While positioning (countdown), the flicker scores build up.
        val hits = run(Scene(bush = true), 240, ignoreWind = true)
        assertTrue("detected at $hits", hits.none { it >= 20 })
        assertTrue(run(Scene(bush = true), 240, ignoreWind = false).any { it >= 20 })
    }

    @Test
    fun aTortoiseIsSeenEvenInTheWind() {
        val scene = Scene(windDensity = 0.12f, bush = true, tortoiseFrom = 100)
        val hits = run(scene, 240, ignoreWind = true)
        // (The first seconds, before the bush's flicker is known, are positioning.)
        assertFalse("false alarm at $hits", hits.any { it in 20 until 100 })
        assertTrue("tortoise missed", hits.any { it in 100..110 })
        // It keeps being seen while it walks.
        assertTrue(hits.count { it >= 100 } > 100)
    }
}
