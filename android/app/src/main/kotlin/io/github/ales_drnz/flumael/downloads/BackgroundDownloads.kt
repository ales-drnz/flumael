package io.github.ales_drnz.flumael.downloads

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.os.Build
import android.util.Log
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.github.ales_drnz.flumael.MainActivity
import io.github.ales_drnz.flumael.R

/**
 * The downloads that go on with the app out of sight
 * (lib/infrastructure/downloads/background_downloads.dart).
 *
 * Dart fetches the songs. The job holds the process, on Android 14 and later,
 * and its notification says how far they are. Everything here runs on the main
 * thread.
 */
object BackgroundDownloads {
    private const val TAG = "BackgroundDownloads"
    private const val JOB = 4301
    private const val CHANNEL = "downloads"

    /** What the notification says. */
    private class Words(call: MethodCall) {
        val title: String = call.argument<String>("title").orEmpty()
        val text: String = call.argument<String>("text").orEmpty()
        val percent: Int = call.argument<Int>("percent") ?: 0
        val stop: String = call.argument<String>("stop").orEmpty()
        val channel: String = call.argument<String>("channel").orEmpty()
    }

    private var messenger: BinaryMessenger? = null
    private var channel: MethodChannel? = null

    /** Null when there is nothing to do. */
    private var words: Words? = null
    private var running: Pair<DownloadsJob, JobParameters>? = null

    fun attach(context: Context, messenger: BinaryMessenger) {
        val app = context.applicationContext
        this.messenger = messenger
        channel = MethodChannel(messenger, "flumael/background_downloads").apply {
            setMethodCallHandler { call, result -> told(app, call, result) }
        }
    }

    /** The engine goes, and who fetches with it: what is left waits for it. */
    fun detach(context: Context, messenger: BinaryMessenger) {
        // An activity made anew has attached its own before this one goes.
        if (this.messenger !== messenger) return
        this.messenger = null
        channel = null
        end(context.applicationContext)
    }

    private fun told(context: Context, call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "begin" -> result.success(begin(context, call))
            "update" -> {
                words = Words(call)
                show()
                result.success(true)
            }
            "end" -> {
                end(context)
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    private fun begin(context: Context, call: MethodCall): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) return false
        words = Words(call)
        // Not "NETWORK_TYPE_ANY": that wants a network that
        // reaches the internet, and a server at home needs none. A VPN is one too.
        val network = NetworkRequest.Builder()
            .addCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
            .removeCapability(NetworkCapabilities.NET_CAPABILITY_NOT_VPN)
        if (call.argument<Boolean>("mobile") != true) {
            network.addCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED)
        }
        val bytes = call.argument<Number>("bytes")?.toLong() ?: 0
        val job = JobInfo.Builder(JOB, ComponentName(context, DownloadsJob::class.java))
            .setUserInitiated(true)
            .setRequiredNetwork(network.build())
            .setEstimatedNetworkBytes(
                if (bytes > 0) bytes else JobInfo.NETWORK_BYTES_UNKNOWN.toLong(),
                JobInfo.NETWORK_BYTES_UNKNOWN.toLong(),
            )
            .build()
        val taken = try {
            scheduler(context).schedule(job) == JobScheduler.RESULT_SUCCESS
        } catch (e: RuntimeException) {
            // Out of sight already, or refused by the maker's own rules.
            Log.w(TAG, "The system took no job", e)
            false
        }
        if (!taken) words = null
        return taken
    }

    private fun end(context: Context) {
        words = null
        running?.let { (job, params) -> job.jobFinished(params, false) }
        running = null
        scheduler(context).cancel(JOB)
    }

    private fun show() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.UPSIDE_DOWN_CAKE) return
        val (job, params) = running ?: return
        val words = words ?: return
        job.setNotification(
            params,
            JOB,
            notification(job, words),
            JobService.JOB_END_NOTIFICATION_POLICY_REMOVE,
        )
    }

    private fun notification(context: Context, words: Words): Notification {
        // Made again it only takes the name, which is in the app's language.
        context.getSystemService(NotificationManager::class.java).createNotificationChannel(
            NotificationChannel(CHANNEL, words.channel, NotificationManager.IMPORTANCE_LOW)
                .apply { setShowBadge(false) },
        )
        val open = PendingIntent.getActivity(
            context,
            JOB,
            Intent(context, MainActivity::class.java)
                .setAction(Intent.ACTION_MAIN)
                .addCategory(Intent.CATEGORY_LAUNCHER)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE,
        )
        val stop = PendingIntent.getBroadcast(
            context,
            JOB,
            Intent(context, StopDownloads::class.java),
            PendingIntent.FLAG_IMMUTABLE,
        )
        return Notification.Builder(context, CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_flumael)
            .setContentTitle(words.title)
            .setContentText(words.text)
            .setProgress(100, words.percent, false)
            .setCategory(Notification.CATEGORY_PROGRESS)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(open)
            .addAction(Notification.Action.Builder(null, words.stop, stop).build())
            .build()
    }

    /** False when there is nobody to fetch: a process just started for the job. */
    internal fun started(job: DownloadsJob, params: JobParameters): Boolean {
        if (words == null || channel == null) return false
        running = job to params
        show()
        channel?.invokeMethod("started", null)
        return true
    }

    /** The system stops it. True to be run again when it can. */
    internal fun stopped(params: JobParameters): Boolean {
        // One that a newer job took the place of says nothing of this one.
        if (running?.second?.jobId != params.jobId) return false
        running = null
        channel?.invokeMethod("paused", null)
        return words != null
    }

    internal fun stopPressed() {
        channel?.invokeMethod("stop", null)
    }

    private fun scheduler(context: Context) = context.getSystemService(JobScheduler::class.java)
}

class DownloadsJob : JobService() {
    override fun onStartJob(params: JobParameters): Boolean =
        BackgroundDownloads.started(this, params)

    override fun onStopJob(params: JobParameters): Boolean = BackgroundDownloads.stopped(params)
}

/** "Stop" in the notification. */
class StopDownloads : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = BackgroundDownloads.stopPressed()
}
