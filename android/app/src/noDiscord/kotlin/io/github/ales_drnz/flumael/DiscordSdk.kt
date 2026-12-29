package io.github.ales_drnz.flumael

import android.app.Activity

/** In place of src/discord, in a build without Discord's SDK. */
object DiscordSdk {
    fun prepare(activity: Activity) = Unit

    fun reopened(activity: Activity) = Unit
}
