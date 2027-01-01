package io.github.ales_drnz.flumael.widget

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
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
    /** Null where it has no heart to press. */
    val favourite: Boolean?,
    val upNext: List<Next>,
) {
    class Next(val id: String, val title: String, val artist: String, val cover: Bitmap?)

    companion object {
        /** A song that is up next is drawn small. */
        private const val NEXT_PX = 160

        /** Large enough for the widest widget on a dense screen. */
        private const val COVER_PX = 480

        private fun folder(context: Context) = File(context.noBackupFilesDir, "home_widget")
        private fun words(context: Context) = File(folder(context), "song.json")
        private fun cover(context: Context) = File(folder(context), "cover.jpg")
        private fun next(context: Context) = File(folder(context), "next.json")
        private fun nextCover(context: Context, at: Int) = File(folder(context), "next_$at.jpg")

        /** Null when there is none, or it cannot be read. */
        fun read(context: Context): HomeWidgetSong? = try {
            val json = JSONObject(words(context).readText())
            val colours = json.getJSONArray("colours")
            HomeWidgetSong(
                title = json.getString("title"),
                artist = json.getString("artist"),
                at = json.optInt("at"),
                colours = colours.ints(),
                cover = BitmapFactory.decodeFile(cover(context).path),
                favourite = if (json.isNull("favourite")) null else json.getBoolean("favourite"),
                upNext = readNext(context),
            )
        } catch (_: IOException) {
            null
        } catch (_: JSONException) {
            null
        }

        private fun readNext(context: Context): List<Next> = try {
            val all = JSONArray(next(context).readText())
            List(all.length()) { i ->
                val song = all.getJSONObject(i)
                Next(
                    id = song.getString("id"),
                    title = song.getString("title"),
                    artist = song.getString("artist"),
                    cover = BitmapFactory.decodeFile(nextCover(context, i).path),
                )
            }
        } catch (_: IOException) {
            emptyList()
        } catch (_: JSONException) {
            emptyList()
        }

        fun saveNext(context: Context, songs: List<Map<String, Any?>>) {
            folder(context).mkdirs()
            val all = JSONArray()
            for ((i, song) in songs.withIndex()) {
                saveCover(nextCover(context, i), song["cover"] as ByteArray?, NEXT_PX)
                all.put(
                    JSONObject()
                        .put("id", song["id"])
                        .put("title", song["title"])
                        .put("artist", song["artist"])
                )
            }
            next(context).writeWhole(all)
        }

        fun save(context: Context, call: MethodCall) {
            folder(context).mkdirs()
            if (call.hasArgument("cover")) {
                saveCover(cover(context), call.argument("cover"), COVER_PX)
            }
            val colours = call.argument<List<Number>>("colours")!!
            val json = JSONObject()
                .put("title", call.argument<String>("title"))
                .put("artist", call.argument<String>("artist"))
                .put("favourite", call.argument<Boolean>("favourite") ?: JSONObject.NULL)
                .put("at", call.argument<Int>("at") ?: 0)
                .put("server", call.argument<String>("server"))
                .put("colours", JSONArray(colours.map { it.toInt() }))
            words(context).writeWhole(json)
        }

        /** Forgets the song, or only one of [server]'s. Answers whether it did. */
        fun forget(context: Context, server: String?) =
            forgetFolder(folder(context), words(context), server)
    }
}
