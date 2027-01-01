package io.github.ales_drnz.flumael.widget

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.os.Handler
import android.os.Looper
import android.util.Log
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * Between the app and its widgets (lib/player/audio/services/home_widget.dart).
 *
 * The song is on disk ([HomeWidgetSong]) and outlives the process. The player
 * does not: a press that finds none starts it, with no window ([PlayerStart]).
 */
object HomeWidget {
    private const val TAG = "HomeWidget"

    /** A mix may have to be fetched. A receiver has ten seconds in all. */
    private const val MIX_MS = 9000L

    /** How long Dart has to answer a press before the app is opened. */
    private const val ANSWER_MS = 3000L

    /** Files and drawing, one at a time and never on the main thread. */
    private val work = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    private var messenger: BinaryMessenger? = null
    @Volatile
    private var channel: MethodChannel? = null

    /** Whether the song is in the player, and its Play or Pause. */
    @Volatile
    private var ready = false

    @Volatile
    private var playing = false

    /** What waits for Dart to be listening. */
    private var waiting: (() -> Unit)? = null

    val hasPlayer: Boolean get() = channel != null

    /** The app is on its way, to play: the widget says so. */
    @Volatile
    private var starting = false

    fun showStarting(context: Context, now: Boolean) {
        if (starting == now) return
        starting = now
        draw(context)
    }

    /** Calls [then] once Dart answers the buttons, on the main thread. */
    fun onceListening(then: () -> Unit) {
        waiting = then
    }

    fun attach(context: Context, messenger: BinaryMessenger) {
        val app = context.applicationContext
        this.messenger = messenger
        channel = MethodChannel(messenger, "flumael/home_widget").apply {
            setMethodCallHandler { call, result -> told(app, call, result) }
        }
    }

    /** The engine goes, and the player with it. */
    fun detach(context: Context, messenger: BinaryMessenger) {
        // An activity made anew has attached its own before this one goes.
        if (this.messenger !== messenger) return
        this.messenger = null
        channel = null
        rest()
        draw(context)
    }

    private fun rest() {
        ready = false
        playing = false
    }

    private fun told(context: Context, call: MethodCall, result: MethodChannel.Result) {
        val change: () -> Unit = when (call.method) {
            "hello" -> {
                result.success(null)
                waiting?.invoke()
                waiting = null
                return
            }
            "show" -> {
                {
                    HomeWidgetSong.save(context, call)
                    // Not when the engine has gone since.
                    ready = channel != null
                    playing = ready && call.argument<Boolean>("playing") == true
                }
            }
            "upNext" -> {
                { HomeWidgetSong.saveNext(context, call.arguments()!!) }
            }
            "mixes" -> {
                { HomeMixes.save(context, call) }
            }
            "rest" -> {
                { rest() }
            }
            "forget" -> {
                {
                    val server = call.arguments as String?
                    if (HomeWidgetSong.forget(context, server)) rest()
                    HomeMixes.forget(context, server)
                }
            }
            else -> return result.notImplemented()
        }
        work.execute {
            try {
                change()
                drawNow(context)
                main.post { result.success(null) }
            } catch (e: Exception) {
                main.post { result.error("home_widget", e.toString(), null) }
            }
        }
    }

    /**
     * A button. [done] says whether the player did it: not when the process was
     * gone, or has nothing to play.
     */
    fun press(
        context: Context,
        action: String,
        patience: Long = if (action.startsWith("mix:")) MIX_MS else ANSWER_MS,
        done: (Boolean) -> Unit,
    ) {
        var open = true
        fun answer(did: Boolean) {
            if (!open) return
            open = false
            showStarting(context, false)
            // A mix that is gone says nothing of the song.
            if (!did && !action.startsWith("mix:")) {
                rest()
                draw(context)
            }
            done(did)
        }
        val channel = channel ?: return answer(false)
        main.postDelayed({ answer(false) }, patience)
        channel.invokeMethod(action, null, object : MethodChannel.Result {
            override fun success(result: Any?) = answer(result == true)
            override fun error(code: String, message: String?, details: Any?) = answer(false)
            override fun notImplemented() = answer(false)
        })
    }

    /** Draws [ids], or every widget there is, then calls [then]. */
    fun draw(context: Context, ids: IntArray? = null, then: () -> Unit = {}) {
        val app = context.applicationContext
        work.execute {
            try {
                drawNow(app, ids)
            } catch (e: Exception) {
                Log.w(TAG, "The widget could not be drawn", e)
            } finally {
                then()
            }
        }
    }

    private fun drawNow(context: Context, ids: IntArray? = null) {
        val manager = AppWidgetManager.getInstance(context) ?: return
        fun of(widget: Class<*>) = manager.getAppWidgetIds(ComponentName(context, widget))
            .filter { ids == null || it in ids }

        fun show(on: List<Int>, look: HomeWidgetDrawing) {
            for (id in on) {
                manager.updateAppWidget(id, look.views(manager.getAppWidgetOptions(id)))
            }
        }
        // Nothing is read for a widget nobody has.
        of(HomeWidgetProvider::class.java).takeIf { it.isNotEmpty() }?.let {
            show(it, HomeWidgetLook(context, HomeWidgetSong.read(context), ready, playing, starting))
        }
        of(HomeMixesProvider::class.java).takeIf { it.isNotEmpty() }?.let {
            show(it, HomeMixesLook(context, HomeMixes.read(context), starting))
        }
    }
}
