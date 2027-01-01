package io.github.ales_drnz.flumael

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.ActivityInfo
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.net.Uri
import android.os.Bundle
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.github.ales_drnz.flumael.widget.PlayerStart

class MainActivity : FlutterActivity() {
    /** Those waiting for the answer to the audio permission's dialog. */
    private val waiting = mutableListOf<MethodChannel.Result>()

    /** The app's own link it was last opened with, until Dart takes it. */
    private var link: String? = null
    private var links: MethodChannel? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        orient(resources.configuration)
        // Not again when the activity is made anew, nor from the recent apps.
        if (savedInstanceState == null &&
            intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY == 0
        ) {
            link = linkOf(intent)
        }
        super.onCreate(savedInstanceState)
        DiscordSdk.reopened(this)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        link = linkOf(intent) ?: return
        links?.invokeMethod("link", null)
    }

    private fun linkOf(intent: Intent): String? =
        intent.data?.takeIf { intent.action == Intent.ACTION_VIEW && it.scheme == "flumael" }
            ?.toString()

    /** A foldable changes size while the app is open. */
    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        orient(newConfig)
    }

    /** A phone stays upright; a tablet or an open foldable turns freely. */
    private fun orient(config: Configuration) {
        val wanted = if (config.smallestScreenWidthDp < TABLET_WIDTH_DP) {
            ActivityInfo.SCREEN_ORIENTATION_USER_PORTRAIT
        } else {
            ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED
        }
        if (requestedOrientation != wanted) requestedOrientation = wanted
    }

    /** The engine was running before this activity: the widget started it. */
    private var started = false

    override fun provideFlutterEngine(context: Context): FlutterEngine? =
        PlayerStart.takeEngine()?.also { started = true }

    /** Also one the widget started: the app ends with its activity. */
    override fun shouldDestroyEngineWithHost() = true

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        AppChannels.attach(this, flutterEngine.dartExecutor.binaryMessenger)
        // lib/shared/services/discord/discord_sdk_client.dart
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "flumael/discord")
            .setMethodCallHandler { call, result ->
                if (call.method == "prepare") {
                    DiscordSdk.prepare(this)
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
        if (started) {
            DiscordSdk.prepare(this)
            AppChannels.discordReady()
        }
        // lib/shared/services/app_links.dart
        links = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "flumael/links").apply {
            setMethodCallHandler { call, result ->
                if (call.method == "take") {
                    result.success(link)
                    link = null
                } else {
                    result.notImplemented()
                }
            }
            // Dart asked before there was an activity.
            if (started && link != null) invokeMethod("link", null)
        }
        // lib/shared/services/age_signal.dart
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "flumael/age_range")
            .setMethodCallHandler { call, result ->
                if (call.method == "read") {
                    AgeRange.read(this, result::success)
                } else {
                    result.notImplemented()
                }
            }
        // lib/shared/services/share_text.dart
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "flumael/share")
            .setMethodCallHandler { call, result ->
                val text = call.argument<String>("text")
                if (call.method == "text" && text != null) {
                    val send = Intent(Intent.ACTION_SEND)
                        .setType("text/plain")
                        .putExtra(Intent.EXTRA_TEXT, text)
                    startActivity(Intent.createChooser(send, null))
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
        // lib/shared/services/permissions/permission_backend.dart
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "flumael/permissions")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // Refused once, the system may be asked once more; refused
                    // twice, it shows nothing.
                    "maySayWhy" -> result.success(
                        shouldShowRequestPermissionRationale(
                            when (call.arguments) {
                                "audio" -> AppChannels.audioPermission
                                else -> "android.permission.POST_NOTIFICATIONS"
                            }
                        )
                    )
                    "openSettings" -> {
                        val page = if (call.arguments == "notifications") {
                            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                        } else {
                            Intent(
                                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.fromParts("package", packageName, null),
                            )
                        }
                        result.success(
                            try {
                                startActivity(page)
                                true
                            } catch (_: ActivityNotFoundException) {
                                false
                            }
                        )
                    }
                    else -> result.notImplemented()
                }
            }
        // lib/infrastructure/storage/audio_access.dart
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "flumael/audio_access")
            .setMethodCallHandler { call, result ->
                when {
                    call.method == "granted" -> result.success(
                        AppChannels.audioGranted(this)
                    )
                    call.method != "request" -> result.notImplemented()
                    AppChannels.audioGranted(this) ->
                        result.success(true)
                    else -> {
                        waiting += result
                        if (waiting.size == 1) {
                            requestPermissions(arrayOf(AppChannels.audioPermission), AUDIO_REQUEST)
                        }
                    }
                }
            }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        AppChannels.detach(this, flutterEngine.dartExecutor.binaryMessenger)
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != AUDIO_REQUEST) return
        // An interrupted dialog answers with nothing, which is a no.
        val granted = grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED
        waiting.forEach { it.success(granted) }
        waiting.clear()
    }

    private companion object {
        const val AUDIO_REQUEST = 4201
        const val TABLET_WIDTH_DP = 600
    }
}
