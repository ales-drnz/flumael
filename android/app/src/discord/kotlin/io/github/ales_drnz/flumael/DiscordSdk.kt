package io.github.ales_drnz.flumael

import android.app.Activity
import com.discord.socialsdk.DiscordSocialSdkInit

/** Discord's SDK, in a build that has it. It is loaded only once asked for. */
object DiscordSdk {
    private var prepared = false

    /** From `DiscordSdkClient.open`: the SDK reaches Discord through [activity]. */
    fun prepare(activity: Activity) {
        prepared = true
        DiscordSocialSdkInit.setEngineActivity(activity)
    }

    /** The app was opened again, with another activity. */
    fun reopened(activity: Activity) {
        if (prepared) DiscordSocialSdkInit.setEngineActivity(activity)
    }
}
