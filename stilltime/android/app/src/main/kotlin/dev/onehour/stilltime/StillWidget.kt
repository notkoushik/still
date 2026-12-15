package dev.onehour.stilltime

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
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
            STUDY, WORK, START_FAV -> "start"
            PAUSE -> "pause"
            RESUME -> "resume"
            STOP -> "stop"
            else -> "read"
        }
        val args = mutableMapOf<String, Any?>(
            "kind" to (intent.getStringExtra("kind") ?: if (intent.action == WORK) "work" else "study"),
            "id" to intent.getLongExtra("id", -1L)
        )
        val topicId = intent.getLongExtra("topicId", -1L)
        if (topicId > 0L) args["topicId"] = topicId
        Logbook.change(context, method, args, finish = { pending.finish() })
    }

    companion object {
        private const val STUDY = "dev.onehour.stilltime.STUDY"
        private const val WORK = "dev.onehour.stilltime.WORK"
        private const val START_FAV = "dev.onehour.stilltime.START_FAV"
        private const val PAUSE = "dev.onehour.stilltime.PAUSE"
        private const val RESUME = "dev.onehour.stilltime.RESUME"
        private const val STOP = "dev.onehour.stilltime.STOP"

        internal fun render(
            ctx: Context,
            rows: List<Row>,
            topics: List<Row> = emptyList(),
            settings: Map<String, String> = emptyMap()
        ) {
            val wm = AppWidgetManager.getInstance(ctx)
            val ids = wm.getAppWidgetIds(ComponentName(ctx, StillWidget::class.java))
            if (ids.isEmpty()) return
            val v = RemoteViews(ctx.packageName, R.layout.still)
            val now = System.currentTimeMillis()
            val boundaryHour = (settings["study_day_hour"]?.toIntOrNull() ?: 0).coerceIn(0, 6)
            val hideNotes = settings["hide_widget_notes"] == "1"

            val cal = Calendar.getInstance().apply {
                timeInMillis = now - boundaryHour * 3600_000L
                set(Calendar.HOUR_OF_DAY, 0)
                set(Calendar.MINUTE, 0)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
            val dayStart = cal.timeInMillis + boundaryHour * 3600_000L
            cal.add(Calendar.DAY_OF_MONTH, 1)
            val dayEnd = cal.timeInMillis + boundaryHour * 3600_000L
            val date = SimpleDateFormat("d MMM", Locale.getDefault()).format(java.util.Date(dayStart))

            fun saved(kind: String): String {
                val ms = rows.filter {
                    it["kind"] == kind && it["end"] != null && it["isBreak"] != true
                }.sumOf { row ->
                    @Suppress("UNCHECKED_CAST")
                    val segs = row["segments"] as? List<Map<String, Any?>>
                    if (!segs.isNullOrEmpty()) {
                        segs.sumOf { seg ->
                            val sStart = seg["start"] as Long
                            val sEnd = (seg["end"] as? Long) ?: now
                            (minOf(sEnd, dayEnd) - maxOf(sStart, dayStart)).coerceAtLeast(0L)
                        }
                    } else {
                        (minOf(row["end"] as Long, dayEnd) - maxOf(row["start"] as Long, dayStart))
                            .coerceAtLeast(0L)
                    }
                }
                return when {
                    ms < 60000 -> "${ms / 1000}s"
                    ms < 3600000 -> "${ms / 60000}m"
                    else -> "${ms / 3600000}h ${ms / 60000 % 60}m"
                }
            }

            val live = rows.firstOrNull { it["end"] == null }
            val pinned = topics.filter { it["archived"] != true && it["pinned"] == true }.take(3)
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE

            fun tap(
                action: String,
                id: Long = -1L,
                topicId: Long = -1L,
                kind: String? = null
            ): PendingIntent {
                val target = Intent(ctx, StillWidget::class.java)
                    .setAction(action)
                    .putExtra("id", id)
                    .putExtra("topicId", topicId)
                if (kind != null) target.putExtra("kind", kind)
                val reqCode = action.hashCode() + id.toInt() * 31 + topicId.toInt() * 17
                return PendingIntent.getBroadcast(ctx, reqCode, target, flags)
            }

            v.setOnClickPendingIntent(
                R.id.open_app,
                PendingIntent.getActivity(
                    ctx,
                    0,
                    Intent(ctx, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
                    flags
                )
            )

            val lastCompleted = rows.firstOrNull { it["end"] != null && it["isBreak"] != true }
            val lastNextStep = if (hideNotes) {
                null
            } else {
                (lastCompleted?.get("nextStep") as? String)?.trim()?.takeIf { it.isNotEmpty() }
            }
            val lastTopicName = (lastCompleted?.get("topicName") as? String)?.takeIf { it.isNotBlank() }

            if (live == null) {
                v.setViewVisibility(R.id.live_buttons, View.GONE)
                v.setViewVisibility(R.id.counter, View.GONE)

                if (lastNextStep != null) {
                    val subject = lastTopicName ?: if (lastCompleted?.get("kind") == "work") "Work" else "Study"
                    v.setTextViewText(R.id.heading, "Continue $subject")
                    v.setTextViewText(
                        R.id.summary,
                        "Next: $lastNextStep   ·   Study ${saved("study")}  Work ${saved("work")}"
                    )
                } else {
                    v.setTextViewText(R.id.heading, "Still   /   Start a session")
                    v.setTextViewText(
                        R.id.summary,
                        "$date   ·   Saved     Study ${saved("study")}    Work ${saved("work")}"
                    )
                }

                if (pinned.isNotEmpty()) {
                    v.setViewVisibility(R.id.start_buttons, View.GONE)
                    v.setViewVisibility(R.id.pinned_buttons, View.VISIBLE)
                    val favViews = listOf(R.id.fav_1, R.id.fav_2, R.id.fav_3)
                    for (i in favViews.indices) {
                        val viewId = favViews[i]
                        if (i < pinned.size) {
                            val t = pinned[i]
                            val tid = t["id"] as Long
                            val tName = t["name"] as String
                            val tKind = t["kind"] as String
                            v.setViewVisibility(viewId, View.VISIBLE)
                            v.setTextViewText(viewId, tName)
                            v.setInt(
                                viewId,
                                "setBackgroundResource",
                                if (tKind == "work") R.drawable.work else R.drawable.study
                            )
                            v.setOnClickPendingIntent(
                                viewId,
                                tap(START_FAV, topicId = tid, kind = tKind)
                            )
                        } else {
                            v.setViewVisibility(viewId, View.GONE)
                        }
                    }
                } else {
                    v.setViewVisibility(R.id.pinned_buttons, View.GONE)
                    v.setViewVisibility(R.id.start_buttons, View.VISIBLE)
                    v.setOnClickPendingIntent(R.id.study_button, tap(STUDY, kind = "study"))
                    v.setOnClickPendingIntent(R.id.work_button, tap(WORK, kind = "work"))
                }
            } else {
                v.setViewVisibility(R.id.start_buttons, View.GONE)
                v.setViewVisibility(R.id.pinned_buttons, View.GONE)
                v.setViewVisibility(R.id.live_buttons, View.VISIBLE)
                v.setViewVisibility(R.id.counter, View.VISIBLE)
                v.setTextViewText(
                    R.id.summary,
                    "$date   ·   Saved     Study ${saved("study")}    Work ${saved("work")}"
                )

                val id = live["id"] as Long
                val isBreak = live["isBreak"] == true
                val label = when {
                    isBreak -> "Break"
                    live["kind"] == "work" -> "Work"
                    else -> "Study"
                }
                val topic = (live["topicName"] as? String)?.takeIf { it.isNotBlank() }
                val pausedAt = (live["pausedAt"] as? Number)?.toLong()
                val accumulatedMs = (live["accumulatedMs"] as? Number)?.toLong() ?: 0L
                val activeStart = (live["activeStart"] as? Number)?.toLong() ?: (live["start"] as Long)
                val targetMs = (live["targetMs"] as? Number)?.toLong()
                val elapsed = if (pausedAt != null) {
                    accumulatedMs
                } else {
                    accumulatedMs + (now - activeStart).coerceAtLeast(0L)
                }

                val headingText = when {
                    pausedAt != null && topic != null -> "Paused   ·   $topic"
                    pausedAt != null -> "Paused   ·   $label"
                    topic != null && !isBreak -> "$label   ·   $topic"
                    else -> "$label   ·   In progress"
                }
                v.setTextViewText(R.id.heading, headingText)

                if (pausedAt != null) {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                        v.setChronometerCountDown(R.id.counter, false)
                    }
                    v.setChronometer(R.id.counter, SystemClock.elapsedRealtime() - elapsed, null, false)
                    v.setTextViewText(R.id.pause_resume_button, "Resume")
                    v.setOnClickPendingIntent(R.id.pause_resume_button, tap(RESUME, id = id))
                } else {
                    if (targetMs != null && targetMs > 0L) {
                        val remaining = (targetMs - elapsed).coerceAtLeast(0L)
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                            v.setChronometerCountDown(R.id.counter, true)
                        }
                        v.setChronometer(R.id.counter, SystemClock.elapsedRealtime() + remaining, null, true)
                    } else {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                            v.setChronometerCountDown(R.id.counter, false)
                        }
                        v.setChronometer(R.id.counter, SystemClock.elapsedRealtime() - elapsed, null, true)
                    }
                    v.setTextViewText(R.id.pause_resume_button, "Pause")
                    v.setOnClickPendingIntent(R.id.pause_resume_button, tap(PAUSE, id = id))
                }
                v.setOnClickPendingIntent(R.id.stop_button, tap(STOP, id = id))
            }
            wm.updateAppWidget(ids, v)
        }
    }
}
