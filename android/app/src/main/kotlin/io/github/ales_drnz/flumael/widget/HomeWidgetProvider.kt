package io.github.ales_drnz.flumael.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.os.Bundle
import io.github.ales_drnz.flumael.MainActivity

/** The widget's own events, and its buttons. */
class HomeWidgetProvider : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action?.takeIf { it.startsWith(PRESS) }?.removePrefix(PRESS)
            ?: return super.onReceive(context, intent)
        if (!HomeWidget.hasPlayer) {
            // The system ended the app without a word, and the widget still had
            // its Pause: nothing plays.
            if (action == "pause") return draw(context, null)
            if (PlayerStart.start(context)) return
        }
        val pending = goAsync()
        HomeWidget.press(context.applicationContext, action) { did ->
            if (!did) context.startActivity(openApp(context))
            pending.finish()
        }
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) =
        draw(context, ids)

    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        id: Int,
        options: Bundle,
    ) = draw(context, intArrayOf(id))

    private fun draw(context: Context, ids: IntArray?) {
        val pending = goAsync()
        HomeWidget.draw(context, ids) { pending.finish() }
    }

    companion object {
        private const val PRESS = "io.github.ales_drnz.flumael.widget."

        /** As the launcher opens it: the app where it was left. */
        fun openApp(context: Context) = Intent(context, MainActivity::class.java)
            .setAction(Intent.ACTION_MAIN)
            .addCategory(Intent.CATEGORY_LAUNCHER)
            .addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED
            )

        fun opening(context: Context): PendingIntent = PendingIntent.getActivity(
            context,
            0,
            openApp(context),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )

        /** [action] is what Dart is asked for: `play`, `pause` or `next`. */
        fun pressing(context: Context, action: String): PendingIntent =
            PendingIntent.getBroadcast(
                context,
                0,
                Intent(context, HomeWidgetProvider::class.java)
                    .setAction(PRESS + action)
                    .addFlags(Intent.FLAG_RECEIVER_FOREGROUND),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
    }
}
