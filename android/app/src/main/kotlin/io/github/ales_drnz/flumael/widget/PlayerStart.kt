package io.github.ales_drnz.flumael.widget

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.util.Log
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.github.ales_drnz.flumael.AppChannels
import io.github.ales_drnz.flumael.R

/**
 * A widget's Play with the app gone: the app starts with no window, puts its
 * queue back and plays it, or the mix that was pressed.
 *
 * The service only keeps the process while that is on its way: then the
 * playback's own does. The engine waits for the activity, which takes it
 * ([takeEngine]) and ends it with itself, as one of its own.
 */
class PlayerStart : Service() {
    private val main = Handler(Looper.getMainLooper())
    private var under = false
    private var action = "play"

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        try {
            val notification = notification()
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    NOTIFICATION, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK,
                )
            } else {
                startForeground(NOTIFICATION, notification)
            }
        } catch (e: IllegalStateException) {
            Log.w(TAG, "The player may not start from here", e)
            stopSelf()
            return START_NOT_STICKY
        }
        // Pressed again meanwhile: once is enough.
        if (under) return START_NOT_STICKY
        under = true
        action = intent?.getStringExtra(ACTION) ?: "play"
        HomeWidget.showStarting(this, true)
        main.postDelayed(::stopSelf, MOST_MS)
        if (HomeWidget.hasPlayer) play() else {
            HomeWidget.onceListening(::play)
            try {
                startEngine(applicationContext)
            } catch (e: Exception) {
                Log.w(TAG, "The player did not start", e)
                stopSelf()
            }
        }
        return START_NOT_STICKY
    }

    private fun play() = HomeWidget.press(applicationContext, action, ANSWER_MS) { did ->
        if (!did) {
            dropEngine(applicationContext)
            // Nothing to play: to choose something, where the system allows it.
            startActivity(HomeWidgetProvider.openApp(this))
        }
        // The playback's own service comes with the sound.
        main.postDelayed(::stopSelf, if (did) HANDOVER_MS else 0)
    }

    override fun onDestroy() {
        main.removeCallbacksAndMessages(null)
        HomeWidget.showStarting(this, false)
        super.onDestroy()
    }

    private fun notification(): Notification {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel(
                    CHANNEL,
                    getString(R.string.home_widget_starting),
                    NotificationManager.IMPORTANCE_LOW,
                )
            )
        }
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        return builder
            .setSmallIcon(R.drawable.ic_stat_playback)
            .setContentTitle(getString(R.string.home_widget_starting))
            .setContentIntent(HomeWidgetProvider.opening(this))
            .build()
    }

    companion object {
        private const val TAG = "PlayerStart"
        private const val ACTION = "action"
        private const val CHANNEL = "player_start"
        private const val NOTIFICATION = 4202

        /** The app starts, reads its library's choice and opens a file. */
        private const val ANSWER_MS = 20_000L
        private const val HANDOVER_MS = 8_000L
        private const val MOST_MS = 40_000L

        /** The one with no window, until an activity takes it. */
        private var engine: FlutterEngine? = null

        /** False when the system does not allow it now. */
        fun start(context: Context, action: String): Boolean = try {
            val intent = Intent(context, PlayerStart::class.java).putExtra(ACTION, action)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
            true
        } catch (e: IllegalStateException) {
            Log.w(TAG, "The player may not start from here", e)
            false
        }

        private fun startEngine(app: Context) {
            if (engine != null) return
            val engine = FlutterEngine(app)
            this.engine = engine
            // Nobody looks: no frame is drawn until an activity takes it.
            engine.lifecycleChannel.appIsPaused()
            AppChannels.attach(app, engine.dartExecutor.binaryMessenger)
            engine.dartExecutor.executeDartEntrypoint(
                DartExecutor.DartEntrypoint.createDefault()
            )
        }

        /** The running app, for the activity: it is the activity's from now on. */
        fun takeEngine(): FlutterEngine? = engine.also { engine = null }

        private fun dropEngine(app: Context) {
            val engine = takeEngine() ?: return
            AppChannels.detach(app, engine.dartExecutor.binaryMessenger)
            engine.destroy()
        }
    }
}
