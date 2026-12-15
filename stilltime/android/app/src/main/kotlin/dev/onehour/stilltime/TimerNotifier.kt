package dev.onehour.stilltime

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.SystemClock

internal object TimerNotifier {
    private const val CHANNEL_LIVE = "still_live"
    private const val CHANNEL_ALERTS = "still_alerts"
    private const val ID_LIVE = 4110
    private const val ID_ALERT = 4111
    private const val REQ_COMPLETE = 4120
    private const val REQ_FORGOTTEN = 4121
    private const val FORGOTTEN_THRESHOLD_MS = 3L * 3600_000L

    const val ACTION_PAUSE = "dev.onehour.stilltime.TIMER_PAUSE"
    const val ACTION_RESUME = "dev.onehour.stilltime.TIMER_RESUME"
    const val ACTION_STOP = "dev.onehour.stilltime.TIMER_STOP"
    const val ACTION_COMPLETE = "dev.onehour.stilltime.TIMER_COMPLETE"
    const val ACTION_FORGOTTEN = "dev.onehour.stilltime.TIMER_FORGOTTEN"
    const val ACTION_START_BREAK = "dev.onehour.stilltime.TIMER_START_BREAK"

    private fun ensureChannels(ctx: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (nm.getNotificationChannel(CHANNEL_LIVE) == null) {
            nm.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_LIVE,
                    "Active timer",
                    NotificationManager.IMPORTANCE_LOW
                ).apply {
                    description = "Shows your running or paused focus timer"
                    setShowBadge(false)
                    lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                }
            )
        }
        if (nm.getNotificationChannel(CHANNEL_ALERTS) == null) {
            nm.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ALERTS,
                    "Timer alerts",
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "Countdown, Pomodoro, and forgotten timer reminders"
                    lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                }
            )
        }
    }

    private fun canNotify(ctx: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return true
        return ctx.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
    }

    fun sync(ctx: Context, live: Row?) {
        val app = ctx.applicationContext
        val nm = app.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        cancelAlarms(app)
        if (live == null) {
            nm.cancel(ID_LIVE)
            return
        }

        val now = System.currentTimeMillis()
        val id = live["id"] as Long
        val kind = live["kind"] as String
        val topicName = (live["topicName"] as? String)?.takeIf { it.isNotBlank() }
        val titleNote = (live["title"] as? String)?.takeIf { it.isNotBlank() }
        val mode = live["mode"] as? String ?: "stopwatch"
        val targetMs = (live["targetMs"] as? Number)?.toLong()
        val breakMs = (live["breakMs"] as? Number)?.toLong()
        val isBreak = live["isBreak"] == true
        val pausedAt = (live["pausedAt"] as? Number)?.toLong()
        val accumulatedMs = (live["accumulatedMs"] as? Number)?.toLong() ?: 0L
        val activeStart = (live["activeStart"] as? Number)?.toLong() ?: (live["start"] as Long)

        val elapsedMs = if (pausedAt != null) {
            accumulatedMs
        } else {
            accumulatedMs + (now - activeStart).coerceAtLeast(0L)
        }

        if (pausedAt == null) {
            if (targetMs != null && targetMs > 0L) {
                val remaining = (targetMs - elapsedMs).coerceAtLeast(500L)
                scheduleExact(
                    app,
                    REQ_COMPLETE,
                    SystemClock.elapsedRealtime() + remaining,
                    Intent(app, TimerReceiver::class.java).apply {
                        action = ACTION_COMPLETE
                        putExtra("id", id)
                        putExtra("kind", kind)
                        putExtra("topicName", topicName)
                        putExtra("targetMs", targetMs)
                        putExtra("breakMs", breakMs ?: 0L)
                        putExtra("isBreak", isBreak)
                    }
                )
            } else if (mode == "stopwatch" && elapsedMs < FORGOTTEN_THRESHOLD_MS) {
                val untilRemind = FORGOTTEN_THRESHOLD_MS - elapsedMs
                scheduleExact(
                    app,
                    REQ_FORGOTTEN,
                    SystemClock.elapsedRealtime() + untilRemind,
                    Intent(app, TimerReceiver::class.java).apply {
                        action = ACTION_FORGOTTEN
                        putExtra("id", id)
                    }
                )
            }
        }

        if (!canNotify(app)) return
        ensureChannels(app)

        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val openApp = PendingIntent.getActivity(
            app,
            0,
            Intent(app, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            flags
        )
        fun actionPending(action: String, req: Int): PendingIntent =
            PendingIntent.getBroadcast(
                app,
                req,
                Intent(app, TimerReceiver::class.java).setAction(action).putExtra("id", id),
                flags
            )

        val label = when {
            isBreak -> "Break"
            kind == "work" -> "Work"
            else -> "Study"
        }
        val heading = if (topicName != null && !isBreak) "$label · $topicName" else label

        @Suppress("DEPRECATION")
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(app, CHANNEL_LIVE)
        } else {
            Notification.Builder(app)
        }

        builder
            .setSmallIcon(R.drawable.ic_still_notif)
            .setContentTitle(heading)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(openApp)

        if (pausedAt != null) {
            builder.setContentText("Paused · ${formatClock(elapsedMs)}")
            builder.setUsesChronometer(false)
            builder.addAction(
                Notification.Action.Builder(
                    null,
                    "Resume",
                    actionPending(ACTION_RESUME, 4201)
                ).build()
            )
        } else {
            if (targetMs != null && targetMs > 0L) {
                val remaining = (targetMs - elapsedMs).coerceAtLeast(0L)
                builder.setWhen(now + remaining)
                builder.setUsesChronometer(true)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                    builder.setChronometerCountDown(true)
                }
                builder.setContentText(titleNote ?: (if (isBreak) "Rest & recharge" else "Focus countdown"))
            } else {
                builder.setWhen(now - elapsedMs)
                builder.setUsesChronometer(true)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                    builder.setChronometerCountDown(false)
                }
                builder.setContentText(titleNote ?: "Stopwatch running")
            }
            builder.addAction(
                Notification.Action.Builder(
                    null,
                    "Pause",
                    actionPending(ACTION_PAUSE, 4202)
                ).build()
            )
        }

        builder.addAction(
            Notification.Action.Builder(
                null,
                "Stop",
                actionPending(ACTION_STOP, 4203)
            ).build()
        )

        nm.notify(ID_LIVE, builder.build())
    }

    fun showCompletionAlert(
        ctx: Context,
        isBreak: Boolean,
        targetMs: Long,
        breakMs: Long,
        kind: String,
        topicName: String?
    ) {
        val app = ctx.applicationContext
        if (!canNotify(app)) return
        ensureChannels(app)
        val nm = app.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val openApp = PendingIntent.getActivity(
            app,
            1,
            Intent(app, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            flags
        )

        @Suppress("DEPRECATION")
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(app, CHANNEL_ALERTS)
        } else {
            Notification.Builder(app)
        }

        val title = if (isBreak) {
            "Break complete"
        } else if (topicName != null) {
            "$topicName · ${formatBrief(targetMs)} complete"
        } else {
            "Focus block complete (${formatBrief(targetMs)})"
        }
        val body = when {
            isBreak -> "Ready to start your next focus session?"
            breakMs > 0L -> "Saved to History. Take a ${formatBrief(breakMs)} break?"
            else -> "Session saved to History."
        }

        builder
            .setSmallIcon(R.drawable.ic_still_notif)
            .setContentTitle(title)
            .setContentText(body)
            .setAutoCancel(true)
            .setContentIntent(openApp)

        if (!isBreak && breakMs > 0L) {
            val breakIntent = PendingIntent.getBroadcast(
                app,
                4204,
                Intent(app, TimerReceiver::class.java).apply {
                    action = ACTION_START_BREAK
                    putExtra("kind", kind)
                    putExtra("breakMs", breakMs)
                },
                flags
            )
            builder.addAction(
                Notification.Action.Builder(
                    null,
                    "Start ${formatBrief(breakMs)} break",
                    breakIntent
                ).build()
            )
        }

        nm.notify(ID_ALERT, builder.build())
    }

    fun showForgottenAlert(ctx: Context, sessionId: Long) {
        val app = ctx.applicationContext
        if (!canNotify(app)) return
        ensureChannels(app)
        val nm = app.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val openApp = PendingIntent.getActivity(
            app,
            2,
            Intent(app, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            flags
        )
        val stopIntent = PendingIntent.getBroadcast(
            app,
            4205,
            Intent(app, TimerReceiver::class.java)
                .setAction(ACTION_STOP)
                .putExtra("id", sessionId),
            flags
        )

        @Suppress("DEPRECATION")
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(app, CHANNEL_ALERTS)
        } else {
            Notification.Builder(app)
        }
        builder
            .setSmallIcon(R.drawable.ic_still_notif)
            .setContentTitle("Timer still running (3h+)")
            .setContentText("Tap to trim or pause if you stepped away.")
            .setAutoCancel(true)
            .setContentIntent(openApp)
            .addAction(Notification.Action.Builder(null, "Stop now", stopIntent).build())

        nm.notify(ID_ALERT, builder.build())
    }

    private fun scheduleExact(ctx: Context, req: Int, triggerAtElapsed: Long, intent: Intent) {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = PendingIntent.getBroadcast(
            ctx,
            req,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val canExact = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            am.canScheduleExactAlarms()
        } else {
            true
        }
        if (canExact) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                am.setExactAndAllowWhileIdle(AlarmManager.ELAPSED_REALTIME_WAKEUP, triggerAtElapsed, pi)
            } else {
                am.setExact(AlarmManager.ELAPSED_REALTIME_WAKEUP, triggerAtElapsed, pi)
            }
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            am.setAndAllowWhileIdle(AlarmManager.ELAPSED_REALTIME_WAKEUP, triggerAtElapsed, pi)
        } else {
            am.set(AlarmManager.ELAPSED_REALTIME_WAKEUP, triggerAtElapsed, pi)
        }
    }

    private fun cancelAlarms(ctx: Context) {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val flags = PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
        for ((req, act) in listOf(REQ_COMPLETE to ACTION_COMPLETE, REQ_FORGOTTEN to ACTION_FORGOTTEN)) {
            val pi = PendingIntent.getBroadcast(
                ctx,
                req,
                Intent(ctx, TimerReceiver::class.java).setAction(act),
                flags
            )
            if (pi != null) {
                am.cancel(pi)
                pi.cancel()
            }
        }
    }

    private fun formatClock(ms: Long): String {
        val s = (ms / 1000L).coerceAtLeast(0L)
        val h = s / 3600L
        val m = (s % 3600L) / 60L
        val sec = s % 60L
        return "%02d:%02d:%02d".format(h, m, sec)
    }

    private fun formatBrief(ms: Long): String {
        val m = (ms / 60_000L).coerceAtLeast(1L)
        return if (m < 60L) "${m}m" else "${m / 60L}h ${m % 60L}m"
    }
}

class TimerReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val pending = goAsync()
        val id = intent.getLongExtra("id", -1L)
        when (intent.action) {
            TimerNotifier.ACTION_PAUSE ->
                Logbook.change(context, "pause", mapOf("id" to id), finish = { pending.finish() })
            TimerNotifier.ACTION_RESUME ->
                Logbook.change(context, "resume", mapOf("id" to id), finish = { pending.finish() })
            TimerNotifier.ACTION_STOP ->
                Logbook.change(context, "stop", mapOf("id" to id), finish = { pending.finish() })
            TimerNotifier.ACTION_START_BREAK -> {
                val breakMs = intent.getLongExtra("breakMs", 300_000L)
                val kind = intent.getStringExtra("kind") ?: "study"
                Logbook.change(
                    context,
                    "start",
                    mapOf(
                        "kind" to kind,
                        "title" to "Break",
                        "mode" to "countdown",
                        "targetMs" to breakMs,
                        "isBreak" to true
                    ),
                    finish = { pending.finish() }
                )
            }
            TimerNotifier.ACTION_COMPLETE -> {
                val targetMs = intent.getLongExtra("targetMs", 0L)
                val breakMs = intent.getLongExtra("breakMs", 0L)
                val isBreak = intent.getBooleanExtra("isBreak", false)
                val kind = intent.getStringExtra("kind") ?: "study"
                val topicName = intent.getStringExtra("topicName")
                Logbook.change(
                    context,
                    "stop",
                    mapOf("id" to id),
                    finish = {
                        TimerNotifier.showCompletionAlert(
                            context,
                            isBreak = isBreak,
                            targetMs = targetMs,
                            breakMs = breakMs,
                            kind = kind,
                            topicName = topicName
                        )
                        pending.finish()
                    }
                )
            }
            TimerNotifier.ACTION_FORGOTTEN -> {
                TimerNotifier.showForgottenAlert(context, id)
                pending.finish()
            }
            else -> pending.finish()
        }
    }
}
