package dev.onehour.stilltime

import android.app.AppOpsManager
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.BitmapDrawable
import android.net.Uri
import android.os.Build
import android.os.Process
import android.provider.Settings
import java.io.ByteArrayOutputStream
import java.io.File
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

internal data class AppUsageSummary(
    val packageName: String,
    val appName: String,
    val category: String,
    val durationMs: Long,
    val opens: Int
)

internal data class DayScreenSummary(
    val dateKey: String,
    val totalMs: Long,
    val productiveMs: Long,
    val distractionMs: Long,
    val neutralMs: Long,
    val unlocks: Int,
    val longestIdleMs: Long,
    val apps: List<AppUsageSummary>,
    val hourlyMs: List<Long> = List(24) { 0L }
)

internal data class SessionPhoneSummary(
    val screenMs: Long,
    val unlocks: Int
)

internal object ScreenTime {
    private const val LOOKBACK_MS = 6L * 3600L * 1000L

    private val productiveKeywords = listOf(
        "termux", "github", "notion", "obsidian", "anki", "duolingo", "coursera",
        "udemy", "edx", "khanacademy", "kindle", "docs.editors", "visualstudio",
        "vscode", "acode", "pydroid", "leetcode", "sololearn", "chatgpt",
        "claude", "perplexity", "slack", "teams", "zoom", "stilltime",
        "todoist", "ticktick", "calendar", "keep"
    )

    private val distractionKeywords = listOf(
        "instagram", "tiktok", "musically", "facebook", "snapchat", "twitter",
        "com.x.", "reddit", "netflix", "primevideo", "hotstar", "disney",
        "twitch", "pinterest", "tinder", "bumble", "pubg", "freefire",
        "clash", "brawlstars", "roblox", "minecraft", "youtube", "shorts"
    )

    private val fixedExcluded = setOf(
        "android",
        "com.android.systemui",
        "com.android.permissioncontroller",
        "com.google.android.permissioncontroller",
        "com.android.packageinstaller",
        "com.google.android.packageinstaller",
        "com.android.launcher",
        "com.android.launcher3",
        "com.google.android.apps.nexuslauncher",
        "com.miui.home",
        "com.mi.android.globallauncher",
        "com.sec.android.app.launcher",
        "com.oppo.launcher",
        "com.oneplus.launcher"
    )

    fun dateKeyFor(timeMs: Long): String =
        SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date(timeMs))

    fun midnightOf(timeMs: Long, dayOffset: Int = 0): Long {
        val cal = Calendar.getInstance().apply {
            timeInMillis = timeMs
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
            if (dayOffset != 0) add(Calendar.DAY_OF_MONTH, dayOffset)
        }
        return cal.timeInMillis
    }

    fun hasPermission(context: Context): Boolean {
        val appOps = context.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            appOps.unsafeCheckOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                context.packageName
            )
        } else {
            @Suppress("DEPRECATION")
            appOps.checkOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                context.packageName
            )
        }
        return mode == AppOpsManager.MODE_ALLOWED
    }

    fun openUsageSettings(context: Context) {
        val specific = Intent(
            Settings.ACTION_USAGE_ACCESS_SETTINGS,
            Uri.fromParts("package", context.packageName, null)
        ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        val fallback = Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        try {
            if (specific.resolveActivity(context.packageManager) != null) {
                context.startActivity(specific)
            } else {
                context.startActivity(fallback)
            }
        } catch (_: Exception) {
            context.startActivity(fallback)
        }
    }

    private fun excludedPackages(context: Context): Set<String> {
        val excluded = fixedExcluded.toMutableSet()
        val homeIntent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
        val resolved = context.packageManager.resolveActivity(
            homeIntent,
            PackageManager.MATCH_DEFAULT_ONLY
        )
        resolved?.activityInfo?.packageName?.let { excluded.add(it) }
        return excluded
    }

    fun defaultCategory(context: Context, packageName: String): String {
        val lower = packageName.lowercase(Locale.US)
        if (productiveKeywords.any { lower.contains(it) }) return "productive"
        if (distractionKeywords.any { lower.contains(it) }) return "distraction"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val info = runCatching {
                context.packageManager.getApplicationInfo(packageName, 0)
            }.getOrNull()
            if (info != null) {
                return when (info.category) {
                    ApplicationInfo.CATEGORY_PRODUCTIVITY -> "productive"
                    ApplicationInfo.CATEGORY_GAME,
                    ApplicationInfo.CATEGORY_SOCIAL,
                    ApplicationInfo.CATEGORY_VIDEO -> "distraction"
                    else -> "neutral"
                }
            }
        }
        return "neutral"
    }

    fun resolveAppName(context: Context, packageName: String): String {
        val pm = context.packageManager
        val label = runCatching {
            val info = pm.getApplicationInfo(packageName, 0)
            pm.getApplicationLabel(info).toString().trim()
        }.getOrNull()
        if (!label.isNullOrEmpty()) return label
        val tail = packageName.substringAfterLast('.').ifEmpty { packageName }
        return tail.replaceFirstChar {
            if (it.isLowerCase()) it.titlecase(Locale.US) else it.toString()
        }
    }

    fun computeDay(
        context: Context,
        dayMidnightMs: Long,
        endMs: Long,
        rules: Map<String, String>
    ): DayScreenSummary {
        val key = dateKeyFor(dayMidnightMs)
        val usm = context.getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val excluded = excludedPackages(context)
        val queryStart = (dayMidnightMs - LOOKBACK_MS).coerceAtLeast(0L)
        val events = usm.queryEvents(queryStart, endMs)
        val ev = UsageEvents.Event()

        val perAppMs = mutableMapOf<String, Long>()
        val perAppOpens = mutableMapOf<String, Int>()
        val activeSegments = mutableListOf<Pair<Long, Long>>()
        val hourlyBuckets = LongArray(24)

        var currentPkg: String? = null
        var currentStart = 0L
        var lastCountedPkg: String? = null
        var screenOn = true
        var keyguardUnlocks = 0
        var wakeups = 0

        fun flush(untilTs: Long) {
            val pkg = currentPkg
            if (pkg != null && currentStart < untilTs) {
                val clampedStart = maxOf(currentStart, dayMidnightMs)
                val clampedEnd = minOf(untilTs, endMs)
                if (clampedEnd > clampedStart && pkg !in excluded) {
                    val delta = clampedEnd - clampedStart
                    perAppMs[pkg] = (perAppMs[pkg] ?: 0L) + delta
                    activeSegments.add(clampedStart to clampedEnd)
                    distributeSegmentHours(clampedStart, clampedEnd, dayMidnightMs, hourlyBuckets)
                }
            }
            currentStart = untilTs
        }

        while (events.hasNextEvent()) {
            events.getNextEvent(ev)
            val ts = ev.timeStamp
            val pkg = ev.packageName
            when (ev.eventType) {
                UsageEvents.Event.ACTIVITY_RESUMED -> {
                    flush(ts)
                    currentPkg = pkg
                    currentStart = ts
                    screenOn = true
                    if (ts in dayMidnightMs..endMs && pkg != null && pkg !in excluded) {
                        if (pkg != lastCountedPkg) {
                            perAppOpens[pkg] = (perAppOpens[pkg] ?: 0) + 1
                            lastCountedPkg = pkg
                        }
                    }
                }
                UsageEvents.Event.ACTIVITY_PAUSED,
                UsageEvents.Event.ACTIVITY_STOPPED -> {
                    if (pkg == currentPkg) {
                        flush(ts)
                        currentPkg = null
                    }
                }
                UsageEvents.Event.SCREEN_NON_INTERACTIVE,
                UsageEvents.Event.KEYGUARD_SHOWN,
                UsageEvents.Event.DEVICE_SHUTDOWN -> {
                    flush(ts)
                    currentPkg = null
                    lastCountedPkg = null
                    screenOn = false
                }
                UsageEvents.Event.KEYGUARD_HIDDEN -> {
                    if (ts in dayMidnightMs..endMs) keyguardUnlocks++
                }
                UsageEvents.Event.SCREEN_INTERACTIVE -> {
                    if (ts in dayMidnightMs..endMs) wakeups++
                }
            }
        }
        if (currentPkg != null && screenOn) {
            flush(endMs)
        }

        var totalMs = 0L
        var productiveMs = 0L
        var distractionMs = 0L
        var neutralMs = 0L

        val apps = perAppMs.entries
            .filter { it.value >= 1000L }
            .map { (pkg, ms) ->
                val cat = rules[pkg] ?: defaultCategory(context, pkg)
                totalMs += ms
                when (cat) {
                    "productive" -> productiveMs += ms
                    "distraction" -> distractionMs += ms
                    else -> neutralMs += ms
                }
                AppUsageSummary(
                    packageName = pkg,
                    appName = resolveAppName(context, pkg),
                    category = cat,
                    durationMs = ms,
                    opens = perAppOpens[pkg] ?: 1
                )
            }
            .sortedByDescending { it.durationMs }

        val longestIdleMs = computeLongestIdle(activeSegments, dayMidnightMs, endMs)
        val unlocks = if (keyguardUnlocks > 0) keyguardUnlocks else wakeups

        return DayScreenSummary(
            dateKey = key,
            totalMs = totalMs,
            productiveMs = productiveMs,
            distractionMs = distractionMs,
            neutralMs = neutralMs,
            unlocks = unlocks,
            longestIdleMs = longestIdleMs,
            apps = apps,
            hourlyMs = hourlyBuckets.toList()
        )
    }

    private fun distributeSegmentHours(
        startMs: Long,
        endMs: Long,
        dayMidnightMs: Long,
        buckets: LongArray
    ) {
        var cursor = startMs
        while (cursor < endMs) {
            val offsetMs = cursor - dayMidnightMs
            val hour = (offsetMs / 3600_000L).toInt().coerceIn(0, 23)
            val nextBoundary = dayMidnightMs + (hour + 1) * 3600_000L
            val chunkEnd = minOf(endMs, nextBoundary)
            if (chunkEnd > cursor) {
                buckets[hour] += (chunkEnd - cursor)
            }
            if (chunkEnd <= cursor) break
            cursor = chunkEnd
        }
    }

    fun computeSessionUsage(
        context: Context,
        startMs: Long,
        endMs: Long
    ): SessionPhoneSummary? {
        if (!hasPermission(context) || endMs <= startMs) return null
        val summary = computeDay(context, startMs, endMs, emptyMap())
        return SessionPhoneSummary(summary.totalMs, summary.unlocks)
    }

    fun computeSegmentsUsage(
        context: Context,
        segments: List<Pair<Long, Long>>
    ): SessionPhoneSummary? {
        if (!hasPermission(context) || segments.isEmpty()) return null
        var totalMs = 0L
        var totalUnlocks = 0
        for ((s, e) in segments) {
            if (e <= s) continue
            val summary = computeDay(context, s, e, emptyMap())
            totalMs += summary.totalMs
            totalUnlocks += summary.unlocks
        }
        return SessionPhoneSummary(totalMs, totalUnlocks)
    }

    fun suggestTrimTimestamp(
        context: Context,
        sinceMs: Long,
        nowMs: Long
    ): Long? {
        if (!hasPermission(context) || nowMs - sinceMs < 2L * 3600_000L) return null
        val usm = context.getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val events = usm.queryEvents(sinceMs, nowMs)
        val ev = UsageEvents.Event()
        var lastActive = sinceMs
        while (events.hasNextEvent()) {
            events.getNextEvent(ev)
            when (ev.eventType) {
                UsageEvents.Event.ACTIVITY_RESUMED,
                UsageEvents.Event.ACTIVITY_PAUSED,
                UsageEvents.Event.SCREEN_NON_INTERACTIVE,
                UsageEvents.Event.KEYGUARD_HIDDEN -> {
                    if (ev.timeStamp in sinceMs..nowMs) {
                        lastActive = maxOf(lastActive, ev.timeStamp)
                    }
                }
            }
        }
        val idleMs = nowMs - lastActive
        return if (idleMs >= 45L * 60_000L && lastActive > sinceMs + 60_000L) {
            lastActive
        } else {
            null
        }
    }

    private fun computeLongestIdle(
        segments: List<Pair<Long, Long>>,
        windowStart: Long,
        windowEnd: Long
    ): Long {
        if (windowEnd <= windowStart) return 0L
        if (segments.isEmpty()) return windowEnd - windowStart
        val sorted = segments.sortedBy { it.first }
        var longest = (sorted.first().first - windowStart).coerceAtLeast(0L)
        var cursorEnd = sorted.first().second
        for (i in 1 until sorted.size) {
            val (s, e) = sorted[i]
            if (s > cursorEnd) {
                longest = maxOf(longest, s - cursorEnd)
                cursorEnd = e
            } else {
                cursorEnd = maxOf(cursorEnd, e)
            }
        }
        longest = maxOf(longest, (windowEnd - cursorEnd).coerceAtLeast(0L))
        return longest
    }

    fun loadAppIcons(context: Context, packages: List<String>): Map<String, ByteArray> {
        val dir = File(context.cacheDir, "app_icons").apply { mkdirs() }
        val pm = context.packageManager
        val out = mutableMapOf<String, ByteArray>()
        for (pkg in packages.distinct().take(60)) {
            val safe = pkg.replace(Regex("[^a-zA-Z0-9._-]"), "_")
            val file = File(dir, "$safe.png")
            if (file.exists() && file.length() > 0) {
                runCatching { out[pkg] = file.readBytes() }
                continue
            }
            runCatching {
                val drawable = pm.getApplicationIcon(pkg)
                val size = 72
                val bitmap = if (drawable is BitmapDrawable && drawable.bitmap != null) {
                    Bitmap.createScaledBitmap(drawable.bitmap, size, size, true)
                } else {
                    Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888).also { bmp ->
                        val canvas = Canvas(bmp)
                        drawable.setBounds(0, 0, size, size)
                        drawable.draw(canvas)
                    }
                }
                val bytes = ByteArrayOutputStream().use { stream ->
                    bitmap.compress(Bitmap.CompressFormat.PNG, 90, stream)
                    stream.toByteArray()
                }
                file.writeBytes(bytes)
                out[pkg] = bytes
            }
        }
        return out
    }
}
