package dev.onehour.stilltime

import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context

class ScreenTimeSyncJob : JobService() {
    override fun onStartJob(params: JobParameters?): Boolean {
        Logbook.executor.execute {
            runCatching { Logbook.syncScreenTimeOnly(applicationContext) }
            jobFinished(params, false)
        }
        return true
    }

    override fun onStopJob(params: JobParameters?): Boolean = false

    companion object {
        private const val JOB_ID = 4109

        fun schedule(context: Context) {
            val app = context.applicationContext
            val scheduler = app.getSystemService(Context.JOB_SCHEDULER_SERVICE) as JobScheduler
            if (scheduler.getPendingJob(JOB_ID) != null) return
            val info = JobInfo.Builder(
                JOB_ID,
                ComponentName(app, ScreenTimeSyncJob::class.java)
            )
                .setPeriodic(6L * 3600L * 1000L)
                .setRequiresBatteryNotLow(true)
                .build()
            scheduler.schedule(info)
        }
    }
}
