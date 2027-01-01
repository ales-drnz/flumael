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
import android.util.SizeF
import android.view.View
import android.widget.RemoteViews
import io.github.ales_drnz.flumael.R

/** What the widgets are drawn with, at each of the sizes the launcher may give. */
abstract class HomeWidgetDrawing(protected val context: Context) {
    private val resources = context.resources
    private val density = resources.displayMetrics.density
    protected val textScale = resources.configuration.fontScale

    /** The covers drawn so far: two sizes may have the same. */
    private val covers = mutableMapOf<Any, Bitmap>()

    /** One size, in dp. */
    protected abstract fun at(size: SizeF): RemoteViews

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

    protected fun layout(id: Int) = RemoteViews(context.packageName, id)

    protected fun px(dp: Float) = Math.round(dp * density)

    /** The height of a line of text of [sp], with a large font too. */
    protected fun line(sp: Float) = sp * 1.3f * textScale

    protected fun RemoteViews.show(id: Int, shown: Boolean) =
        setViewVisibility(id, if (shown) View.VISIBLE else View.GONE)

    /**
     * [role]'s colour of [colours] through [method]. From Android 12 the
     * launcher has both themes' and turns by itself; before, it is the one of
     * now.
     */
    protected fun RemoteViews.paint(id: Int, method: String, colours: IntArray, role: Int) {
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

    /** The round buttons' colours. */
    protected fun RemoteViews.paintButtons(colours: IntArray) {
        paint(R.id.play_fill, FILTER, colours, ACTION)
        paint(R.id.play_glyph, FILTER, colours, ON_ACTION)
        for (id in intArrayOf(R.id.next_fill, R.id.previous_fill, R.id.favourite_fill)) {
            paint(id, FILTER, colours, FILL)
        }
        for (id in intArrayOf(R.id.next_glyph, R.id.previous_glyph, R.id.favourite_glyph)) {
            paint(id, FILTER, colours, INK)
        }
    }

    /** [cover], or the note in its place, [side] dp wide. */
    protected fun RemoteViews.cover(
        cover: Bitmap?,
        side: Float,
        colours: IntArray,
        ink: Int = INK,
        corner: Float = COVER_CORNER,
    ) {
        show(R.id.cover, cover != null)
        show(R.id.no_cover, cover == null)
        paint(R.id.no_cover, FILTER, colours, ink)
        setImageViewBitmap(
            if (cover != null) R.id.cover else R.id.no_cover,
            covers.getOrPut(Triple(cover, px(side), corner)) {
                if (cover != null) rounded(cover, px(side), px(side), corner) else noCover(px(side))
            },
        )
    }

    protected fun rowCover(size: SizeF) =
        minOf(size.height - 2 * ROW_INSET, size.width - 2 * ROW_INSET - GAP - BUTTON)
            .coerceAtLeast(LEAST_COVER)

    /** A row lower than its button and the insets gives up some of them. */
    protected fun RemoteViews.rowPadding(size: SizeF) {
        val above = ((size.height - BUTTON) / 2).coerceIn(0f, ROW_INSET)
        setViewPadding(R.id.content, px(ROW_INSET), px(above), px(ROW_INSET), px(above))
    }

    /** One cell: a square in the middle of it, with the same edge round the cover. */
    protected fun RemoteViews.square(cover: Bitmap?, size: SizeF) {
        val side = minOf(size.width, size.height)
        val beside = px((size.width - side) / 2)
        val above = px((size.height - side) / 2)
        setViewPadding(android.R.id.background, beside, above, beside, above)
        show(R.id.cover, cover != null)
        if (cover != null) {
            val drawn = px(side - 2 * CELL_INSET)
            setImageViewBitmap(R.id.cover, covers.getOrPut(Triple(cover, drawn, COVER_CORNER)) {
                rounded(cover, drawn, drawn, COVER_CORNER)
            })
        }
    }

    /** [cover] over all of [width] by [height], with its corners: a widget
     * clips nothing before Android 12. */
    private fun rounded(cover: Bitmap, width: Int, height: Int, corner: Float): Bitmap {
        val out = Bitmap.createBitmap(
            width.coerceAtLeast(1), height.coerceAtLeast(1), Bitmap.Config.ARGB_8888,
        )
        val scale = maxOf(width.toFloat() / cover.width, height.toFloat() / cover.height)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        paint.shader = BitmapShader(cover, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP).apply {
            setLocalMatrix(Matrix().apply {
                setScale(scale, scale)
                postTranslate((width - cover.width * scale) / 2, (height - cover.height * scale) / 2)
            })
        }
        val radius = corner * density
        Canvas(out).drawRoundRect(
            0f, 0f, width.toFloat(), height.toFloat(), radius, radius, paint,
        )
        return out.apply { this.density = resources.displayMetrics.densityDpi }
    }

    private fun noCover(side: Int): Bitmap {
        val out = Bitmap.createBitmap(
            side.coerceAtLeast(1), side.coerceAtLeast(1), Bitmap.Config.ARGB_8888,
        )
        context.getDrawable(R.drawable.home_widget_no_cover)!!.apply {
            setBounds(0, 0, side, side)
            draw(Canvas(out))
        }
        return out.apply { this.density = resources.displayMetrics.densityDpi }
    }

    /** The six [ids] in the light theme, and then in the dark one. */
    protected fun themed(ids: List<Int>): IntArray =
        intArrayOf(Configuration.UI_MODE_NIGHT_NO, Configuration.UI_MODE_NIGHT_YES)
            .flatMap { night ->
                val themed = context.createConfigurationContext(
                    Configuration(resources.configuration).apply {
                        uiMode = uiMode and Configuration.UI_MODE_NIGHT_MASK.inv() or night
                    }
                )
                ids.map(themed::getColor)
            }
            .toIntArray()

    protected companion object {
        // Where each colour is in what Dart tells.
        const val GROUND = 0
        const val INK = 1
        const val SOFT = 2
        const val ACTION = 3
        const val ON_ACTION = 4
        const val FILL = 5
        const val ROLES = 6

        const val FILTER = "setColorFilter"
        const val TEXT = "setTextColor"

        /** The launcher takes no more. */
        const val MOST_SIZES = 16

        // In dp. A height under ROW is of one row, and a width from WIDE on has
        // room for words beside a cover.
        const val ROW = 150f
        const val CELL = 130f
        const val WIDE = 240f
        const val TALL = 260f

        // As in the layouts.
        const val INSET = 16f
        const val ROW_INSET = 12f
        const val CELL_INSET = 8f
        const val BUTTON = 48f
        const val GAP = 8f
        const val COVER_CORNER = 20f
        const val ROW_CORNER = 12f
        const val LEAST_COVER = 28f
    }
}
