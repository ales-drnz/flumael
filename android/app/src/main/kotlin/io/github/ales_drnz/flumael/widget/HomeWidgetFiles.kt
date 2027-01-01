package io.github.ales_drnz.flumael.widget

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.ThumbnailUtils
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject
import java.io.File
import java.io.IOException

// What the widgets keep on disk, song and mixes alike.

private const val COLOURS = 12

/** The light theme's six colours and the dark one's. */
internal fun JSONArray.ints() = IntArray(COLOURS) { getInt(it) }

/** Whole or not at all: the process can end at any time. */
internal fun File.writeWhole(json: Any) {
    val next = File("$path.new")
    next.writeText(json.toString())
    if (!next.renameTo(this)) throw IOException("$name was not written")
}

/** A square of at most [most] pixels; without [bytes] the one there goes. */
internal fun saveCover(file: File, bytes: ByteArray?, most: Int) {
    val picture = bytes?.let { BitmapFactory.decodeByteArray(it, 0, it.size) }
    if (picture == null) {
        file.delete()
        return
    }
    val side = minOf(most, picture.width, picture.height)
    val small = ThumbnailUtils.extractThumbnail(picture, side, side)
    file.outputStream().use { small.compress(Bitmap.CompressFormat.JPEG, 90, it) }
}

/** Deletes [folder], or only when [words] in it are [server]'s. Whether it did. */
internal fun forgetFolder(folder: File, words: File, server: String?): Boolean {
    if (server != null) {
        val kept = try {
            JSONObject(words.readText()).getString("server")
        } catch (_: IOException) {
            null
        } catch (_: JSONException) {
            // It cannot be told whose it is: it goes.
            server
        }
        if (kept != server) return false
    }
    if (folder.exists() && !folder.deleteRecursively()) {
        throw IOException("${folder.name} was not deleted")
    }
    return true
}
