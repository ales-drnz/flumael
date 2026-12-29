package io.github.ales_drnz.flumael.widget

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Shader
import android.os.Build
import android.os.Bundle
import android.text.format.DateUtils
import android.util.SizeF
import android.view.View
import android.widget.RemoteViews
import io.github.ales_drnz.flumael.R

/**
 * What the widget shows, at each of the sizes the launcher may give it.
 *
 * With a [ready] player it has Play or Pause, and Next. Without one, the last
 * song in the second ink, where it was left, and a Play that starts it again.
 */
class HomeWidgetLook(
    private val context: Context,
    private val song: HomeWidgetSong?,
    ready: Boolean,
    private val playing: Boolean,
    private val starting: Boolean = false,
) {
    private val ready = ready && song != null
    private val resources = context.resources
    private val density = resources.displayMetrics.density
    private val textScale = resources.configuration.fontScale
    private val colours = song?.colours ?: neutral()

    /** The covers drawn so far, by side: two sizes may have the same. */
    private val covers = mutableMapOf<Int, Bitmap>()

    fun views(options: Bundle): RemoteViews {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            @Suppress("DEPRECATION")
            val sizes = options
                .getParcelableArrayList<SizeF>(AppWidgetManager.OPTION_APPWIDGET_SIZES)
            if (!sizes.isNullOrEmpty()) {
                return RemoteViews(sizes.distinct().take(MOST_SIZES).associateWith(::at))
            }
        }
        fun option(key: String, usual: Int) =
            options.getInt(key).takeIf { it > 0 }?.toFloat() ?: usual.toFloat()

        val upright = SizeF(
            option(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 250),
            option(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 110),
        )
        val turned = SizeF(
            option(AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH, 250),
            option(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 110),
        )
        return RemoteViews(at(turned), at(upright))
    }

    /** One size, in dp. */
    private fun at(size: SizeF): RemoteViews =
        if (size.width >= WIDE) wide(size) else small(size)

    private fun wide(size: SizeF): RemoteViews {
        val side = minOf(size.height - 2 * INSET, (size.width - 3 * INSET) / 2)
            .coerceAtLeast(LEAST_COVER)
        val views = RemoteViews(context.packageName, R.layout.home_widget_wide)
        // As tall as the cover, in the middle.
        val above = (size.height - side) / 2
        views.pad(top = above, bottom = above - AROUND)
        fill(views, side, next = ready, wordsRoom = side + AROUND - PRESSED)
        return views
    }

    private fun small(size: SizeF): RemoteViews {
        val room = size.height - 2 * INSET - GAP
        val side = minOf(size.width - 2 * INSET - GAP - DRAWN, room - line(TITLE) - line(ARTIST))
            .coerceAtLeast(LEAST_COVER)
        val views = RemoteViews(context.packageName, R.layout.home_widget_small)
        views.pad(top = INSET - AROUND, bottom = INSET)
        // One under the other they need two buttons' height.
        val both = side >= 2 * DRAWN + GAP
        fill(views, side, next = ready && both, wordsRoom = room - side)
        return views
    }

    private fun RemoteViews.pad(top: Float, bottom: Float) = setViewPadding(
        R.id.content, px(INSET), px(top), px(INSET - AROUND), px(bottom.coerceAtLeast(0f)),
    )

    /** The height of a line of text of [sp], with a large font too. */
    private fun line(sp: Float) = sp * 1.3f * textScale

    private fun fill(views: RemoteViews, side: Float, next: Boolean, wordsRoom: Float) {
        val ink = if (ready) INK else SOFT
        views.paint(R.id.ground, FILTER, GROUND)
        views.paint(R.id.no_cover, FILTER, ink)
        views.paint(R.id.title, TEXT, ink)
        views.paint(R.id.artist, TEXT, SOFT)
        views.paint(R.id.play_fill, FILTER, ACTION)
        views.paint(R.id.play_glyph, FILTER, ON_ACTION)
        views.paint(R.id.next_fill, FILTER, FILL)
        views.paint(R.id.next_glyph, FILTER, INK)

        val cover = song?.cover
        views.show(R.id.cover, cover != null)
        views.show(R.id.no_cover, cover == null)
        views.setImageViewBitmap(
            if (cover != null) R.id.cover else R.id.no_cover,
            covers.getOrPut(px(side)) { if (cover != null) rounded(cover, px(side)) else noCover(px(side)) },
        )

        val left = song?.at?.takeIf { !ready && it > 0 }
        val artist = when {
            starting -> context.getString(R.string.home_widget_starting)
            left != null -> context.getString(
                R.string.home_widget_resume,
                DateUtils.formatElapsedTime(left.toLong()).removePrefix("0"),
            )
            else -> song?.artist ?: context.getString(R.string.home_widget_nothing)
        }
        val both = line(TITLE) + 2 + line(ARTIST)
        views.setTextViewText(R.id.title, song?.title ?: context.getString(R.string.home_widget_name))
        views.setTextViewText(R.id.artist, artist)
        views.show(R.id.artist, artist.isNotEmpty() && wordsRoom >= both)
        // Whole lines only: a title goes on a second where there is one.
        views.setInt(R.id.title, "setMaxLines", if (wordsRoom >= both + line(TITLE)) 2 else 1)

        val opening = HomeWidgetProvider.opening(context)
        views.setOnClickPendingIntent(android.R.id.background, opening)
        val action = if (playing && ready) "pause" else "play"
        views.setImageViewResource(
            R.id.play_glyph,
            if (action == "pause") R.drawable.home_widget_pause else R.drawable.home_widget_play,
        )
        views.setContentDescription(
            R.id.play,
            context.getString(
                if (action == "pause") R.string.home_widget_pause else R.string.home_widget_play
            ),
        )
        views.setOnClickPendingIntent(
            R.id.play,
            if (song != null) HomeWidgetProvider.pressing(context, action) else opening,
        )
        views.show(R.id.next, next)
        views.setOnClickPendingIntent(R.id.next, HomeWidgetProvider.pressing(context, "next"))
    }

    private fun RemoteViews.show(id: Int, shown: Boolean) =
        setViewVisibility(id, if (shown) View.VISIBLE else View.GONE)

    /**
     * [role]'s colour through [method]. From Android 12 the launcher has both
     * themes' and turns by itself; before, it is the one of now.
     */
    private fun RemoteViews.paint(id: Int, method: String, role: Int) {
        val light = colours[role]
        val dark = colours[ROLES + role]
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            setColorInt(id, method, light, dark)
        } else {
            setInt(id, method, if (isNight) dark else light)
        }
    }

    private val isNight: Boolean
        get() = resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK ==
            Configuration.UI_MODE_NIGHT_YES

    private fun px(dp: Float) = Math.round(dp * density)

    /** The cover with its corners: a widget clips nothing before Android 12. */
    private fun rounded(cover: Bitmap, side: Int): Bitmap {
        val out = Bitmap.createBitmap(side, side, Bitmap.Config.ARGB_8888)
        val scale = side.toFloat() / cover.width
        val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        paint.shader = BitmapShader(cover, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP)
            .apply { setLocalMatrix(Matrix().apply { setScale(scale, scale) }) }
        val corner = COVER_CORNER * density
        Canvas(out).drawRoundRect(0f, 0f, side.toFloat(), side.toFloat(), corner, corner, paint)
        return out.apply { this.density = resources.displayMetrics.densityDpi }
    }

    private fun noCover(side: Int): Bitmap {
        val out = Bitmap.createBitmap(side, side, Bitmap.Config.ARGB_8888)
        context.getDrawable(R.drawable.home_widget_no_cover)!!.apply {
            setBounds(0, 0, side, side)
            draw(Canvas(out))
        }
        return out.apply { this.density = resources.displayMetrics.densityDpi }
    }

    /** With nothing played yet: values/home_widget_colors.xml, in both themes. */
    private fun neutral(): IntArray =
        intArrayOf(Configuration.UI_MODE_NIGHT_NO, Configuration.UI_MODE_NIGHT_YES)
            .flatMap { night ->
                val themed = context.createConfigurationContext(
                    Configuration(resources.configuration).apply {
                        uiMode = uiMode and Configuration.UI_MODE_NIGHT_MASK.inv() or night
                    }
                )
                NEUTRAL.map(themed::getColor)
            }
            .toIntArray()

    private companion object {
        // Where each colour is in HomeWidgetSong.colours.
        const val GROUND = 0
        const val INK = 1
        const val SOFT = 2
        const val ACTION = 3
        const val ON_ACTION = 4
        const val FILL = 5
        const val ROLES = 6
        val NEUTRAL = listOf(
            R.color.home_widget_ground,
            R.color.home_widget_ink,
            R.color.home_widget_soft,
            R.color.home_widget_action,
            R.color.home_widget_on_action,
            R.color.home_widget_fill,
        )

        const val FILTER = "setColorFilter"
        const val TEXT = "setTextColor"

        /** The launcher takes no more. */
        const val MOST_SIZES = 16

        // In dp, as in the layouts.
        const val WIDE = 240f
        const val INSET = 16f
        const val COVER_CORNER = 20f
        const val GAP = 8f

        /** A button as it is drawn and as it is pressed, and what is between. */
        const val DRAWN = 40f
        const val PRESSED = 48f
        const val AROUND = 4f
        const val LEAST_COVER = 28f

        // In sp.
        const val TITLE = 16f
        const val ARTIST = 14f
    }
}
