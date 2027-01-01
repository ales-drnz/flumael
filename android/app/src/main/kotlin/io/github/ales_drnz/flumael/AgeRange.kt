package io.github.ales_drnz.flumael

import android.app.Activity
import com.google.android.gms.tasks.Task
import com.google.android.gms.tasks.Tasks
import com.google.android.play.agesignals.AgeSignalsAccessRequest
import com.google.android.play.agesignals.AgeSignalsManager
import com.google.android.play.agesignals.AgeSignalsManagerFactory
import com.google.android.play.agesignals.AgeSignalsRequest
import com.google.android.play.agesignals.ApplicableAgeFeaturesRequest
import com.google.android.play.agesignals.model.AgeSignalsStatus
import com.google.android.play.agesignals.model.ApplicableAgeFeature

/**
 * The age range of the Google account, asked for only where Google Play says
 * that the law wants it. Null when it does not, when it is not shared and when
 * it cannot be known, as in a copy that Google Play did not install.
 */
object AgeRange {
    /** Answers the lower and the upper bound, either of them null when open. */
    fun read(activity: Activity, answer: (List<Int?>?) -> Unit) {
        val range = runCatching {
            read(activity, AgeSignalsManagerFactory.create(activity.applicationContext))
        }.getOrElse { Tasks.forException(it as? Exception ?: RuntimeException(it)) }
        range.addOnCompleteListener { answer(if (it.isSuccessful) it.result else null) }
    }

    private fun read(activity: Activity, manager: AgeSignalsManager): Task<List<Int?>?> =
        manager.getApplicableAgeFeatures(ApplicableAgeFeaturesRequest.builder().build())
            .onSuccessTask { asked ->
                if (ApplicableAgeFeature.MANDATORY_SHARING !in asked.features()) {
                    return@onSuccessTask Tasks.forResult(null)
                }
                manager.requestAgeSignalsAccess(
                    AgeSignalsAccessRequest.builder().setActivity(activity).build(),
                ).onSuccessTask { access ->
                    if (access.ageSignalsStatus() != AgeSignalsStatus.SHARED) {
                        Tasks.forResult(null)
                    } else {
                        manager.checkAgeSignals(AgeSignalsRequest.builder().build())
                            .onSuccessTask { Tasks.forResult(listOf(it.ageLower(), it.ageUpper())) }
                    }
                }
            }
}
