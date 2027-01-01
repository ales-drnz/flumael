package io.github.ales_drnz.flumael.widget

import android.content.Context
import android.text.format.DateUtils
import android.util.SizeF
import android.widget.RemoteViews
import io.github.ales_drnz.flumael.R

/**
 * What plays, at each size: from Play alone on its cover to the heart, all the
 * buttons and what is up next.
 *
 * With a [ready] player it has Play or Pause, and the rest. Without one, the
 * last song in the second ink, where it was left, and a Play that starts it
 * again.
 */
class HomeWidgetLook(
    context: Context,
    private val song: HomeWidgetSong?,
    ready: Boolean,
    private val playing: Boolean,
    private val starting: Boolean = false,
) : HomeWidgetDrawing(context) {
    private val ready = ready && song != null
    private val colours = song?.colours ?: themed(NEUTRAL)

    override fun at(size: SizeF): RemoteViews {
        val (width, height) = size.width to size.height
        return when {
            height < ROW && width < CELL -> tiny(size)
            height < ROW && width < WIDE -> pair(size)
            height < ROW -> bar(size)
            width < WIDE && height < TALL -> small(size)
            width < WIDE -> column(size)
            rowsIn(height) > 0 && song?.upNext.isNullOrEmpty() -> large(size)
            else -> wide(size)
        }
    }

    private fun tiny(size: SizeF) = layout(R.layout.home_widget_tiny).also {
        it.square(song?.cover, size)
        fill(it)
    }

    private fun pair(size: SizeF) = layout(R.layout.home_widget_pair).also {
        it.rowPadding(size)
        it.cover(rowCover(size))
        fill(it)
    }

    private fun bar(size: SizeF) = layout(R.layout.home_widget_bar).also {
        it.rowPadding(size)
        it.cover(rowCover(size))
        fill(it, next = size.width >= BAR_NEXT, wordsRoom = size.height - 2 * ROW_INSET)
    }

    private fun small(size: SizeF): RemoteViews {
        val room = size.height - 2 * INSET - GAP
        // Next is under Play, beside the words, where both have their height.
        val next = room >= 2 * BUTTON
        val under = maxOf(line(TITLE) + 2 + line(ARTIST), if (next) BUTTON else 0f)
        val side = minOf(size.width - 2 * INSET - GAP - BUTTON, room - under)
            .coerceAtLeast(LEAST_COVER)
        return layout(R.layout.home_widget_small).also {
            it.cover(side)
            fill(it, next = next, wordsRoom = room - side)
        }
    }

    private fun wide(size: SizeF): RemoteViews {
        val rows = minOf(rowsIn(size.height), song?.upNext?.size ?: 0)
        val side = if (rows > 0) TOP_COVER else {
            minOf(size.height - 2 * INSET - APART - BUTTON, size.width * 0.45f)
                .coerceAtLeast(LEAST_COVER)
        }
        return layout(R.layout.home_widget_wide).also {
            it.cover(side)
            // The heart stands at the cover's foot, under the words.
            val hearted = ready && song?.favourite != null
            fill(
                it, next = true, heart = true, wordsRoom = if (hearted) side - BUTTON else side,
                title = LARGE_TITLE, artist = LARGE_ARTIST,
            )
            it.show(R.id.up_next, rows > 0)
            it.removeAllViews(R.id.rows)
            it.paint(R.id.up_next_title, TEXT, colours, SOFT)
            for (next in song?.upNext.orEmpty().take(rows)) it.addView(R.id.rows, row(next))
        }
    }

    /** How many songs up next go under the cover and the buttons. */
    private fun rowsIn(height: Float): Int {
        val room = height - 2 * INSET - TOP_COVER - APART - BUTTON - GAP - line(UP_NEXT)
        val row = GAP + maxOf(ROW_COVER, line(ROW_TITLE) + 2 + line(ROW_ARTIST))
        return (room / row).toInt().coerceAtLeast(0)
    }

    private fun row(next: HomeWidgetSong.Next) = layout(R.layout.home_widget_row).also {
        it.cover(next.cover, ROW_COVER, colours, corner = ROW_CORNER)
        it.setTextViewText(R.id.title, next.title)
        it.setTextViewText(R.id.artist, next.artist)
        it.show(R.id.artist, next.artist.isNotEmpty())
        it.paint(R.id.title, TEXT, colours, if (ready) INK else SOFT)
        it.paint(R.id.artist, TEXT, colours, SOFT)
        it.setOnClickPendingIntent(
            R.id.row,
            if (ready) HomeWidgetProvider.pressing(context, "jump:${next.id}")
            else HomeWidgetProvider.opening(context),
        )
    }

    private fun column(size: SizeF): RemoteViews {
        val words = line(LARGE_TITLE) + 2 + line(LARGE_ARTIST)
        val room = size.height - 2 * INSET - BUTTON - 2 * APART
        val side = minOf(size.width - 2 * INSET, room - maxOf(words, BUTTON))
            .coerceAtLeast(LEAST_COVER)
        return layout(R.layout.home_widget_column).also {
            it.cover(side)
            fill(
                it, next = true, previous = false, heart = true,
                wordsRoom = room + 2 * APART - side, title = LARGE_TITLE, artist = LARGE_ARTIST,
            )
        }
    }

    /** With nothing up next: the cover as large as it can be with the same room round it. */
    private fun large(size: SizeF): RemoteViews {
        val words = maxOf(line(LARGE_TITLE) + 2 + line(LARGE_ARTIST), BUTTON)
        val room = size.height - 2 * INSET - APART
        val side = minOf(size.width - 2 * INSET - GAP - BUTTON, room - words)
            .coerceAtLeast(LEAST_COVER)
        return layout(R.layout.home_widget_large).also {
            it.cover(side)
            fill(
                it, next = true, heart = true, wordsRoom = room - side,
                title = LARGE_TITLE, artist = LARGE_ARTIST,
            )
        }
    }

    private fun RemoteViews.cover(side: Float) =
        cover(song?.cover, side, colours, ink = if (ready) INK else SOFT)

    private fun fill(
        views: RemoteViews,
        next: Boolean = false,
        previous: Boolean = next,
        heart: Boolean = false,
        wordsRoom: Float = 0f,
        title: Float = TITLE,
        artist: Float = ARTIST,
    ) {
        views.paint(R.id.ground, FILTER, colours, GROUND)
        views.paint(R.id.title, TEXT, colours, if (ready) INK else SOFT)
        views.paint(R.id.artist, TEXT, colours, SOFT)
        views.paintButtons(colours)

        val left = song?.at?.takeIf { !ready && it > 0 }
        val under = when {
            starting -> context.getString(R.string.home_widget_starting)
            left != null -> context.getString(
                R.string.home_widget_resume,
                DateUtils.formatElapsedTime(left.toLong()).removePrefix("0"),
            )
            else -> song?.artist ?: context.getString(R.string.home_widget_nothing)
        }
        val both = line(title) + 2 + line(artist)
        views.setTextViewText(R.id.title, song?.title ?: context.getString(R.string.home_widget_name))
        views.setTextViewText(R.id.artist, under)
        views.show(R.id.artist, under.isNotEmpty() && wordsRoom >= both)
        // Whole lines only: a title goes on a second where there is one.
        // What the app says in the artist's place is worth more than the title's.
        val said = song == null || left != null || starting
        val more = !said && wordsRoom >= both + line(title)
        views.setInt(R.id.title, "setMaxLines", if (more) 2 else 1)
        views.setInt(R.id.artist, "setMaxLines", if (said && wordsRoom >= both + line(artist)) 2 else 1)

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
        views.show(R.id.next, ready && next)
        views.setOnClickPendingIntent(R.id.next, HomeWidgetProvider.pressing(context, "next"))
        views.show(R.id.previous, ready && previous)
        views.setOnClickPendingIntent(R.id.previous, HomeWidgetProvider.pressing(context, "previous"))
        val favourite = song?.favourite
        views.show(R.id.favourite, ready && heart && favourite != null)
        views.setImageViewResource(
            R.id.favourite_glyph,
            if (favourite == true) R.drawable.home_widget_favourite
            else R.drawable.home_widget_favourite_line,
        )
        views.setContentDescription(
            R.id.favourite,
            context.getString(
                if (favourite == true) R.string.home_widget_unfavourite
                else R.string.home_widget_favourite
            ),
        )
        views.setOnClickPendingIntent(
            R.id.favourite, HomeWidgetProvider.pressing(context, "favourite"),
        )
    }

    private companion object {
        /** With nothing played yet: values/home_widget_colors.xml. */
        val NEUTRAL = listOf(
            R.color.home_widget_ground,
            R.color.home_widget_ink,
            R.color.home_widget_soft,
            R.color.home_widget_action,
            R.color.home_widget_on_action,
            R.color.home_widget_fill,
        )

        // In dp, as in the layouts.
        const val BAR_NEXT = 300f
        const val TOP_COVER = 100f
        const val ROW_COVER = 48f
        const val APART = 12f

        // In sp, as in the layouts.
        const val TITLE = 16f
        const val ARTIST = 14f
        const val LARGE_TITLE = 20f
        const val LARGE_ARTIST = 15f
        const val UP_NEXT = 14f
        const val ROW_TITLE = 14f
        const val ROW_ARTIST = 12f
    }
}
