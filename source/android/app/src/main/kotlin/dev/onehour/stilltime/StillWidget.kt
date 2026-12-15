package dev.onehour.stilltime

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale

class StillWidget : AppWidgetProvider() {
    override fun onReceive(context: Context, intent: Intent) {
        val pending = goAsync()
        val method = when (intent.action) {
            STUDY, WORK -> "start"
            STOP -> "stop"
            else -> "read"
        }
        val args = mapOf("kind" to if (intent.action == WORK) "work" else "study",
            "id" to intent.getLongExtra("id", -1))
        Logbook.change(context, method, args, finish = { pending.finish() })
    }

    companion object {
        private const val STUDY = "dev.onehour.stilltime.STUDY"
        private const val WORK = "dev.onehour.stilltime.WORK"
        private const val STOP = "dev.onehour.stilltime.STOP"
        internal fun render(ctx: Context, rows: List<Row>) {
            val wm = AppWidgetManager.getInstance(ctx)
            val ids = wm.getAppWidgetIds(ComponentName(ctx, StillWidget::class.java))
            if (ids.isEmpty()) return
            val v = RemoteViews(ctx.packageName, R.layout.still)
            val now = System.currentTimeMillis()
            val cal = Calendar.getInstance().apply {
                timeInMillis = now
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
            val midnight = cal.timeInMillis
            cal.add(Calendar.DAY_OF_MONTH, 1)
            val next = cal.timeInMillis
            val date = SimpleDateFormat("d MMM", Locale.getDefault()).format(java.util.Date(now))
            fun saved(kind: String): String {
                val ms = rows.filter { it["kind"] == kind && it["end"] != null }.sumOf {
                    (minOf(it["end"] as Long, next) - maxOf(it["start"] as Long, midnight)).coerceAtLeast(0L)
                }
                return when {
                    ms < 60000 -> "${ms/1000}s"
                    ms < 3600000 -> "${ms/60000}m"
                    else -> "${ms/3600000}h ${ms/60000%60}m"
                }
            }
            val live = rows.firstOrNull { it["end"] == null }
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            fun tap(action: String, id: Long = -1L): PendingIntent {
                val target = Intent(ctx, StillWidget::class.java).setAction(action).putExtra("id", id)
                return PendingIntent.getBroadcast(ctx, id.toInt(), target, flags)
            }
            v.setOnClickPendingIntent(R.id.open_app, PendingIntent.getActivity(ctx, 0,
                Intent(ctx, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP), flags))
            v.setTextViewText(R.id.summary, "$date   ·   Saved     Study ${saved("study")}    Work ${saved("work")}")
            v.setViewVisibility(R.id.start_buttons, if (live == null) View.VISIBLE else View.GONE)
            v.setViewVisibility(R.id.stop_button, if (live == null) View.GONE else View.VISIBLE)
            v.setViewVisibility(R.id.counter, if (live == null) View.GONE else View.VISIBLE)
            if (live == null) {
                v.setTextViewText(R.id.heading, "Still   /   Start a session")
                v.setOnClickPendingIntent(R.id.study_button, tap(STUDY))
                v.setOnClickPendingIntent(R.id.work_button, tap(WORK))
            } else {
                val label = if (live["kind"] == "work") "Work" else "Study"
                v.setTextViewText(R.id.heading, "$label   ·   In progress")
                val elapsed = (now - (live["start"] as Long)).coerceAtLeast(0L)
                v.setChronometer(R.id.counter, SystemClock.elapsedRealtime() - elapsed, null, true)
                v.setOnClickPendingIntent(R.id.stop_button, tap(STOP, live["id"] as Long))
            }
            wm.updateAppWidget(ids, v)
        }
    }
}
