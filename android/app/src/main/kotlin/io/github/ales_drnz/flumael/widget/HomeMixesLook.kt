package io.github.ales_drnz.flumael.widget

import android.content.Context
import android.util.SizeF
import android.widget.RemoteViews
import io.github.ales_drnz.flumael.R

/**
 * The day's mixes, each with its Play: the first alone and in its own colours
 * where there is room for one, their covers in a row, or both.
 */
class HomeMixesLook(
    context: Context,
    private val mixes: List<HomeMixes.Mix>,
    private val starting: Boolean = false,
) : HomeWidgetDrawing(context) {
    private val colours = themed(NEUTRAL)

    override fun at(size: SizeF): RemoteViews {
        val first = mixes.firstOrNull() ?: return empty(size)
        val (width, height) = size.width to size.height
        return when {
            height < ROW && width < CELL -> tiny(first, size)
            height < ROW && width < WIDE -> pair(first, size)
            height < ROW -> row(size)
            width < WIDE -> small(first, size)
            height < TALL || mixes.size == 1 -> grid(size)
            else -> large(first, size)
        }
    }

    private fun empty(size: SizeF) = layout(R.layout.home_mixes_empty).also {
        it.paint(R.id.ground, FILTER, colours, GROUND)
        it.paint(R.id.title, TEXT, colours, INK)
        // Said whole: where there is little height it is worth more than the icon.
        val said = size.width >= CELL
        val lines = (if (size.width < WIDE) 2 else 1) + if (textScale > 1.3f) 1 else 0
        it.show(R.id.title, said)
        it.setInt(R.id.title, "setMaxLines", 4)
        it.show(R.id.mark, !said || size.height >= 2 * GAP + ICON + 6 + lines * line(NOTHING))
        it.setOnClickPendingIntent(android.R.id.background, HomeWidgetProvider.opening(context))
    }

    private fun tiny(mix: HomeMixes.Mix, size: SizeF) = layout(R.layout.home_widget_tiny).also {
        it.paint(R.id.ground, FILTER, mix.colours, GROUND)
        it.square(mix.cover, size)
        it.one(mix)
    }

    private fun pair(mix: HomeMixes.Mix, size: SizeF) = layout(R.layout.home_widget_pair).also {
        it.paint(R.id.ground, FILTER, mix.colours, GROUND)
        it.rowPadding(size)
        it.cover(mix.cover, rowCover(size), mix.colours)
        it.one(mix)
    }

    private fun small(mix: HomeMixes.Mix, size: SizeF): RemoteViews {
        val words = line(TITLE) + 2 + line(ARTISTS)
        val room = size.height - 2 * INSET - GAP
        val side = minOf(size.width - 2 * INSET - GAP - BUTTON, room - words)
            .coerceAtLeast(LEAST_COVER)
        return layout(R.layout.home_widget_small).also {
            it.paint(R.id.ground, FILTER, mix.colours, GROUND)
            it.cover(mix.cover, side, mix.colours)
            it.words(mix, room - side, TITLE, ARTISTS)
            it.one(mix)
        }
    }

    /** The covers of one row, as many as there is room for. */
    private fun row(size: SizeF) = layout(R.layout.home_mixes_row).also {
        val side = (size.height - 2 * ROW_INSET).coerceAtLeast(LEAST_COVER)
        val width = size.width - 2 * ROW_INSET
        val count = ((width + GAP) / (side + GAP)).toInt().coerceAtLeast(1)
        it.base()
        val above = ((size.height - side) / 2).coerceIn(0f, ROW_INSET)
        // Each cover is in the middle of its share: the first and the last still
        // stand on the inset.
        val gap = if (count > 1) (width - count * side) / (count - 1) else 0f
        val beside = (ROW_INSET - gap / 2).coerceAtLeast(0f)
        it.setViewPadding(R.id.content, px(beside), px(above), px(beside), px(above))
        it.tiles(mixes.take(count), side, names = false, gaps = false)
    }

    /** As few as fill the height, and so as large as they can be. */
    private fun grid(size: SizeF) = layout(R.layout.home_mixes_grid).also {
        val room = size.height - 2 * INSET - HEADER - APART - name()
        val columns = (2..MOST_COLUMNS).firstOrNull { n -> tileWidth(size, n) <= room }
            ?: MOST_COLUMNS
        it.base()
        it.tiles(
            mixes.take(columns), minOf(tileWidth(size, columns), room).coerceAtLeast(LEAST_COVER),
        )
    }

    private fun large(first: HomeMixes.Mix, size: SizeF): RemoteViews {
        val widest = (size.width - 2 * INSET - 3 * APART) * if (size.width < NARROW) 0.5f else 0.6f
        fun box(columns: Int) =
            size.height - 2 * INSET - HEADER - 2 * APART - tileWidth(size, columns) - name()
        // The others as large as they can be without taking from the first.
        val columns = (3..MOST_COLUMNS).firstOrNull { n -> box(n) >= widest + 2 * APART }
            ?: if (size.width < NARROW) 3 else if (size.width < BROAD) 4 else MOST_COLUMNS
        return layout(R.layout.home_mixes_large).also {
            it.base()
            it.tiles(mixes.drop(1).take(columns), tileWidth(size, columns))
            it.paint(R.id.feature_ground, FILTER, first.colours, GROUND)
            // Its box has the same room on every side of it.
            val cover = minOf(box(columns) - 2 * APART, widest)
                .coerceAtLeast(LEAST_COVER)
            it.cover(
                first.cover,
                cover,
                first.colours,
                corner = FEATURE_CORNER,
            )
            it.words(first, cover - BUTTON, LARGE_TITLE, LARGE_ARTISTS)
            it.setInt(R.id.artist, "setMaxLines", 2)
            it.one(first, whole = R.id.feature)
        }
    }

    private fun tileWidth(size: SizeF, columns: Int) =
        (size.width - 2 * INSET - (columns - 1) * TILE_GAP) / columns

    /** A tile's name, and what is over it. */
    private fun name() = 6 + line(NAME)

    private fun RemoteViews.base() {
        paint(R.id.ground, FILTER, colours, GROUND)
        paint(R.id.heading, TEXT, colours, INK)
        setTextViewText(
            R.id.heading,
            context.getString(
                if (starting) R.string.home_widget_starting else R.string.home_mixes_name
            ),
        )
        setOnClickPendingIntent(android.R.id.background, HomeWidgetProvider.opening(context))
    }

    private fun RemoteViews.tiles(
        of: List<HomeMixes.Mix>, side: Float, names: Boolean = true, gaps: Boolean = true,
    ) {
        removeAllViews(R.id.tiles)
        for ((i, mix) in of.withIndex()) {
            if (gaps && i > 0) addView(R.id.tiles, layout(R.layout.home_mixes_gap))
            addView(R.id.tiles, layout(R.layout.home_mixes_tile).also {
                it.cover(mix.cover, side, colours, corner = TILE_CORNER)
                it.paint(R.id.play_fill, FILTER, colours, GROUND)
                it.paint(R.id.play_glyph, FILTER, colours, INK)
                it.paint(R.id.title, TEXT, colours, INK)
                it.setTextViewText(R.id.title, mix.title)
                it.show(R.id.title, names)
                it.setContentDescription(R.id.tile, playing(mix))
                it.setOnClickPendingIntent(R.id.tile, pressing(mix))
            })
        }
    }

    private fun RemoteViews.words(
        mix: HomeMixes.Mix, room: Float, title: Float, artists: Float,
    ) {
        val both = line(title) + 2 + line(artists)
        paint(R.id.title, TEXT, mix.colours, INK)
        paint(R.id.artist, TEXT, mix.colours, SOFT)
        setTextViewText(R.id.title, mix.title)
        setTextViewText(
            R.id.artist,
            if (starting) context.getString(R.string.home_widget_starting) else mix.artists,
        )
        show(R.id.artist, room >= both && (starting || mix.artists.isNotEmpty()))
        setInt(R.id.title, "setMaxLines", if (room >= both + line(title) + line(artists)) 2 else 1)
    }

    /** A widget, or the [whole] of a part of it, that is one mix's. */
    private fun RemoteViews.one(mix: HomeMixes.Mix, whole: Int = android.R.id.background) {
        paintButtons(mix.colours)
        setImageViewResource(R.id.play_glyph, R.drawable.home_widget_play)
        setContentDescription(R.id.play, playing(mix))
        setOnClickPendingIntent(R.id.play, pressing(mix))
        setOnClickPendingIntent(
            whole,
            if (whole == R.id.feature) pressing(mix) else HomeWidgetProvider.opening(context),
        )
    }

    private fun playing(mix: HomeMixes.Mix) =
        context.getString(R.string.home_mixes_play, mix.title)

    private fun pressing(mix: HomeMixes.Mix) =
        HomeWidgetProvider.pressing(context, "mix:${mix.id}")

    private companion object {
        /** The app's own page: values/home_widget_colors.xml. */
        val NEUTRAL = listOf(
            R.color.home_mixes_ground,
            R.color.home_mixes_ink,
            R.color.home_mixes_soft,
            R.color.home_mixes_action,
            R.color.home_mixes_on_action,
            R.color.home_mixes_fill,
        )

        // In dp, as in the layouts.
        const val HEADER = 24f
        const val APART = 12f
        const val TILE_GAP = 10f
        const val TILE_CORNER = 14f
        const val ICON = 40f
        const val FEATURE_CORNER = 10f
        const val MOST_COLUMNS = 5
        const val NARROW = 300f
        const val BROAD = 440f

        // In sp, as in the layouts.
        const val TITLE = 16f
        const val ARTISTS = 14f
        const val LARGE_TITLE = 17f
        const val LARGE_ARTISTS = 13f
        const val NAME = 12f
        const val NOTHING = 14f
    }
}
