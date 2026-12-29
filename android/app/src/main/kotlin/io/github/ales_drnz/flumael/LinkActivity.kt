package io.github.ales_drnz.flumael

import android.app.Activity
import android.content.Intent
import android.os.Bundle

/**
 * Takes a `flumael://` link to the one [MainActivity]. An app that opens a link
 * without a task of its own would otherwise get a second MainActivity, and the
 * data a second engine.
 */
class LinkActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        startActivity(
            Intent(Intent.ACTION_VIEW, intent.data, this, MainActivity::class.java).addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP
            )
        )
        finish()
    }
}
