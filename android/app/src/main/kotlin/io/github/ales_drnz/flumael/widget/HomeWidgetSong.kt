package io.github.ales_drnz.flumael.widget

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.ThumbnailUtils
import io.flutter.plugin.common.MethodCall
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject
import java.io.File
import java.io.IOException

/**
 * The last song the widget was told of, as it is kept on disk.
 *
 * [colours] are the light theme's six and then the dark one's, in the order of
 * `HomeWidget.coloursOf` in Dart.
 */
class HomeWidgetSong(
    val title: String,
    val artist: String,
    /** The second a pause left it at; 0 when that is not known. */
    val at: Int,
    val colours: IntArray,
    val cover: Bitmap?,
) {
    companion object {
        /** Large enough for the widest widget on a dense screen. */
        private const val COVER_PX = 480
        private const val COLOURS = 12

        private fun folder(context: Context) = File(context.noBackupFilesDir, "home_widget")
        private fun words(context: Context) = File(folder(context), "song.json")
        private fun cover(context: Context) = File(folder(context), "cover.jpg")

        /** Null when there is none, or it cannot be read. */
        fun read(context: Context): HomeWidgetSong? = try {
            val json = JSONObject(words(context).readText())
            val colours = json.getJSONArray("colours")
            HomeWidgetSong(
                title = json.getString("title"),
                artist = json.getString("artist"),
                at = json.optInt("at"),
                colours = IntArray(COLOURS) { colours.getInt(it) },
                cover = BitmapFactory.decodeFile(cover(context).path),
            )
        } catch (_: IOException) {
            null
        } catch (_: JSONException) {
            null
        }

        fun save(context: Context, call: MethodCall) {
            folder(context).mkdirs()
            if (call.hasArgument("cover")) saveCover(context, call.argument("cover"))
            val colours = call.argument<List<Number>>("colours")!!
            val json = JSONObject()
                .put("title", call.argument<String>("title"))
                .put("artist", call.argument<String>("artist"))
                .put("at", call.argument<Int>("at") ?: 0)
                .put("server", call.argument<String>("server"))
                .put("colours", JSONArray(colours.map { it.toInt() }))
            // Whole or not at all: the process can end at any time.
            val next = File(folder(context), "song.json.new")
            next.writeText(json.toString())
            if (!next.renameTo(words(context))) throw IOException("song.json was not written")
        }

        private fun saveCover(context: Context, bytes: ByteArray?) {
            val file = cover(context)
            val picture = bytes?.let { BitmapFactory.decodeByteArray(it, 0, it.size) }
            if (picture == null) {
                file.delete()
                return
            }
            val side = minOf(COVER_PX, picture.width, picture.height)
            val small = ThumbnailUtils.extractThumbnail(picture, side, side)
            file.outputStream().use { small.compress(Bitmap.CompressFormat.JPEG, 90, it) }
        }

        /** Forgets the song, or only one of [server]'s. Answers whether it did. */
        fun forget(context: Context, server: String?): Boolean {
            if (server != null) {
                val kept = try {
                    JSONObject(words(context).readText()).getString("server")
                } catch (_: IOException) {
                    null
                } catch (_: JSONException) {
                    // It cannot be told whose it is: it goes.
                    server
                }
                if (kept != server) return false
            }
            val folder = folder(context)
            if (folder.exists() && !folder.deleteRecursively()) {
                throw IOException("the widget's song was not deleted")
            }
            return true
        }
    }
}
