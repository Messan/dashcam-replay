package com.okatana.dashcamreplay

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.hardware.display.DisplayManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.view.Display
import android.view.Surface
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.plugin.common.EventChannel

/**
 * What is recording right now, shared by the screen ([MainActivity]) and
 * the [RecorderService]. It lives as long as the app process, not as long
 * as the screen: recording goes on when the screen is closed.
 */
object Recording {
    /** Id of the Flutter engine kept alive in [FlutterEngineCache]. */
    const val ENGINE_ID = "main"

    var recorder: GaplessRecorder? = null

    /** Sends events to Dart (null while Dart isn't listening). */
    var events: EventChannel.EventSink? = null

    /** Current screen rotation in degrees, read without needing the screen. */
    fun displayRotation(context: Context): Int {
        val display = context.getSystemService(DisplayManager::class.java)
            .getDisplay(Display.DEFAULT_DISPLAY)
        return when (display?.rotation) {
            Surface.ROTATION_90 -> 90
            Surface.ROTATION_180 -> 180
            Surface.ROTATION_270 -> 270
            else -> 0
        }
    }

    /** Stops recording; tells Dart if it was stopped from the notification. */
    fun stop(fromNotification: Boolean, done: () -> Unit = {}) {
        val r = recorder
        recorder = null
        if (fromNotification) events?.success(mapOf("type" to "stopped"))
        if (r == null) done() else r.stop(done)
    }
}

/**
 * Keeps recording while the app is not on screen.
 *
 * ANDROID CONCEPT: foreground service
 * Android stops apps in the background from using the camera, and may
 * kill them to save battery. A *foreground service* tells Android "the
 * user knows this is running": it must show a notification for as long as
 * it runs ("Dashcam Replay is recording", with a Stop button), and in
 * exchange it keeps the camera, the microphone and the process alive.
 */
class RecorderService : Service() {
    private var wakeLock: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            Recording.stop(fromNotification = true)
            stopSelf()
            return START_NOT_STICKY
        }
        val audio = intent?.getBooleanExtra(EXTRA_AUDIO, false) ?: false
        startForegroundCompat(audio)
        // Keep the processor awake with the screen off (encoding needs it).
        if (wakeLock == null) {
            wakeLock = getSystemService(PowerManager::class.java)
                .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "DashcamReplay:recording")
                .apply { acquire(12 * 60 * 60 * 1000L) } // safety limit: 12 hours
        }
        return START_NOT_STICKY
    }

    private fun startForegroundCompat(audio: Boolean) {
        val notification = buildNotification()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            var types = ServiceInfo.FOREGROUND_SERVICE_TYPE_CAMERA
            if (audio) types = types or ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
            startForeground(NOTIFICATION_ID, notification, types)
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun buildNotification(): Notification {
        val manager = getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ID,
                    getString(R.string.channel_recording),
                    NotificationManager.IMPORTANCE_LOW, // no sound, no pop-up
                ).apply { description = getString(R.string.channel_recording_description) },
            )
        }
        val open = PendingIntent.getActivity(
            this, 0,
            Intent(this, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val stop = PendingIntent.getService(
            this, 1,
            Intent(this, RecorderService::class.java).setAction(ACTION_STOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        return builder
            .setSmallIcon(R.drawable.ic_stat_recording)
            .setContentTitle(getString(R.string.notification_title))
            .setContentText(statusText ?: getString(R.string.notification_text))
            .setOngoing(true)
            .setContentIntent(open)
            .addAction(
                Notification.Action.Builder(null, getString(R.string.notification_stop), stop).build(),
            )
            .build()
    }

    /** The app was swiped away from the recent apps: quit for real. */
    override fun onTaskRemoved(rootIntent: Intent?) {
        Recording.stop(fromNotification = false) {
            FlutterEngineCache.getInstance().get(Recording.ENGINE_ID)?.destroy()
            FlutterEngineCache.getInstance().remove(Recording.ENGINE_ID)
        }
        stopSelf()
    }

    override fun onCreate() {
        super.onCreate()
        instance = this
    }

    override fun onDestroy() {
        instance = null
        wakeLock?.let { if (it.isHeld) it.release() }
        wakeLock = null
        super.onDestroy()
    }

    companion object {
        private const val CHANNEL_ID = "recording"
        private const val NOTIFICATION_ID = 1
        private const val ACTION_STOP = "com.okatana.dashcamreplay.STOP"
        private const val EXTRA_AUDIO = "audio"

        private val main = Handler(Looper.getMainLooper())
        private val delayedStop = Runnable { pendingStopContext?.let(::reallyStop) }
        private var pendingStopContext: Context? = null

        /** Replaces the notification's text (null = the default one). */
        private var statusText: String? = null
        private var instance: RecorderService? = null

        /** Updates the text under the notification's title. */
        fun setStatus(context: Context, text: String?) {
            if (text == statusText) return
            statusText = text
            val service = instance ?: return
            context.getSystemService(NotificationManager::class.java)
                .notify(NOTIFICATION_ID, service.buildNotification())
        }

        /** Starts (or updates) the service; call while the app is on screen. */
        fun start(context: Context, audio: Boolean) {
            main.removeCallbacks(delayedStop)
            pendingStopContext = null
            val intent = Intent(context, RecorderService::class.java)
                .putExtra(EXTRA_AUDIO, audio)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        /**
         * Stops the service a moment later, so that a quick restart of the
         * recorder (camera switched, setting changed) doesn't make the
         * notification blink.
         */
        fun stopSoon(context: Context) {
            pendingStopContext = context.applicationContext
            main.removeCallbacks(delayedStop)
            main.postDelayed(delayedStop, 2_000)
        }

        private fun reallyStop(context: Context) {
            pendingStopContext = null
            context.stopService(Intent(context, RecorderService::class.java))
        }
    }
}
