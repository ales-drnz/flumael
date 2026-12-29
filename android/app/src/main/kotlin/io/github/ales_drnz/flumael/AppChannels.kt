package io.github.ales_drnz.flumael

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.StatFs
import android.os.storage.StorageManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.github.ales_drnz.flumael.downloads.BackgroundDownloads
import io.github.ales_drnz.flumael.widget.HomeWidget
import java.io.File
import kotlin.concurrent.thread

/** The channels that need no window: also those of an app the widget started. */
object AppChannels {
    private val main = Handler(Looper.getMainLooper())

    val audioPermission: String
        get() = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            Manifest.permission.READ_MEDIA_AUDIO
        } else {
            Manifest.permission.READ_EXTERNAL_STORAGE
        }

    fun audioGranted(context: Context) =
        context.checkSelfPermission(audioPermission) == PackageManager.PERMISSION_GRANTED

    /** Discord is reached through the activity: what asked for it waits. */
    private val discord = mutableListOf<MethodChannel.Result>()

    fun discordReady() {
        discord.forEach { it.success(null) }
        discord.clear()
    }

    fun attach(context: Context, messenger: BinaryMessenger) {
        val app = context.applicationContext
        // lib/infrastructure/storage/device_space.dart
        MethodChannel(messenger, "flumael/device_space").setMethodCallHandler { call, result ->
            val path = call.arguments as? String
            if (call.method != "read" || path == null) {
                result.notImplemented()
            } else {
                // The system may answer slowly, so never on this thread.
                thread {
                    val space = readSpace(app, path)
                    main.post { result.success(space) }
                }
            }
        }
        // lib/infrastructure/storage/audio_access.dart: the activity's own asks.
        MethodChannel(messenger, "flumael/audio_access").setMethodCallHandler { _, result ->
            result.success(audioGranted(app))
        }
        // lib/shared/services/discord/discord_sdk_client.dart
        MethodChannel(messenger, "flumael/discord").setMethodCallHandler { call, result ->
            if (call.method == "prepare") discord += result else result.notImplemented()
        }
        HomeWidget.attach(app, messenger)
        BackgroundDownloads.attach(app, messenger)
    }

    fun detach(context: Context, messenger: BinaryMessenger) {
        discord.clear()
        HomeWidget.detach(context, messenger)
        BackgroundDownloads.detach(context, messenger)
    }

    /**
     * The free bytes, twice, and all of them; null when they cannot be known.
     * What the system would allot counts other apps' caches, which it clears
     * only for who allots: the smaller of the two is there to be written.
     */
    private fun readSpace(context: Context, path: String): List<Long>? = runCatching {
        val storage = context.getSystemService(StorageManager::class.java)
        val disk = StatFs(path)
        val free = minOf(
            storage.getAllocatableBytes(storage.getUuidForPath(File(path))),
            disk.availableBytes,
        )
        listOf(free, free, disk.totalBytes)
    }.getOrNull()
}
