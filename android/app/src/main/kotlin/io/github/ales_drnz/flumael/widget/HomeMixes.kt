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

/** The day's mixes as the widget was last told of them, kept on disk. */
object HomeMixes {
    class Mix(
        val id: String,
        val title: String,
        val artists: String,
        /** As a song's: [HomeWidgetSong.colours]. */
        val colours: IntArray,
        val cover: Bitmap?,
    )

    /** The first is drawn large, the others small. */
    private const val FIRST_PX = 480
    private const val OTHERS_PX = 240

    private fun folder(context: Context) = File(context.noBackupFilesDir, "home_mixes")
    private fun words(context: Context) = File(folder(context), "mixes.json")
    private fun cover(context: Context, at: Int) = File(folder(context), "mix_$at.jpg")

    /** Empty when there are none, or they cannot be read. */
    fun read(context: Context): List<Mix> = try {
        val all = JSONObject(words(context).readText()).getJSONArray("mixes")
        List(all.length()) { i ->
            val mix = all.getJSONObject(i)
            Mix(
                id = mix.getString("id"),
                title = mix.getString("title"),
                artists = mix.getString("artists"),
                colours = mix.getJSONArray("colours").ints(),
                cover = BitmapFactory.decodeFile(cover(context, i).path),
            )
        }
    } catch (_: IOException) {
        emptyList()
    } catch (_: JSONException) {
        emptyList()
    }

    fun save(context: Context, call: MethodCall) {
        folder(context).mkdirs()
        val told = call.argument<List<Map<String, Any?>>>("mixes")!!
        val all = JSONArray()
        for ((i, mix) in told.withIndex()) {
            saveCover(
                cover(context, i), mix["cover"] as ByteArray?, if (i == 0) FIRST_PX else OTHERS_PX,
            )
            all.put(
                JSONObject()
                    .put("id", mix["id"])
                    .put("title", mix["title"])
                    .put("artists", mix["artists"])
                    .put("colours", JSONArray((mix["colours"] as List<*>).map { (it as Number).toInt() }))
            )
        }
        words(context).writeWhole(
            JSONObject().put("server", call.argument<String>("server")).put("mixes", all)
        )
    }

    fun forget(context: Context, server: String?) =
        forgetFolder(folder(context), words(context), server)
}
