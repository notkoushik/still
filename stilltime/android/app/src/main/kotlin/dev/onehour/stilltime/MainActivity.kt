package dev.onehour.stilltime

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.NotificationManager
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.io.BufferedReader
import java.io.File
import java.io.FileOutputStream
import java.io.InputStreamReader
import java.io.OutputStreamWriter
import java.net.HttpURLConnection
import java.net.URL
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.concurrent.Executors

// The activity, widget, and notification receiver share one process. Serialize
// all SQLite writes and refresh both widget and notification after each change.
internal object Logbook {
    val executor = Executors.newSingleThreadExecutor()
    private val ui = Handler(Looper.getMainLooper())
    var onChange: (() -> Unit)? = null
    private var store: Store? = null
    private var lastScreenSyncAt = 0L
    private var pendingImportJson: String? = null

    private fun db(context: Context): Store =
        store ?: Store(context.applicationContext).also { store = it }

    fun syncScreenTimeOnly(context: Context, force: Boolean = true) {
        val app = context.applicationContext
        if (!ScreenTime.hasPermission(app)) return
        val now = System.currentTimeMillis()
        if (!force && now - lastScreenSyncAt < 10_000L) return
        val s = db(app)
        s.syncRecentScreenTime(app, now)
        lastScreenSyncAt = now
        ScreenTimeSyncJob.schedule(app)
    }

    private fun refreshSurface(app: Context, s: Store, rows: List<Row>, live: Row?) {
        val topics = s.topics()
        val settings = s.settingsMap()
        runCatching { StillWidget.render(app, rows, topics, settings) }.onFailure {
            android.util.Log.e("Still", "Widget refresh failed", it)
        }
        runCatching { TimerNotifier.sync(app, live) }.onFailure {
            android.util.Log.e("Still", "Notification refresh failed", it)
        }
    }

    fun change(
        context: Context,
        method: String,
        args: Map<*, *>,
        result: MethodChannel.Result? = null,
        finish: (() -> Unit)? = null
    ) {
        val app = context.applicationContext
        executor.execute {
            try {
                val s = db(app)
                when (method) {
                    "read" -> syncScreenTimeOnly(app, force = false)
                    "syncScreenTime" -> syncScreenTimeOnly(app, force = true)
                    "setAppCategory" -> {
                        val pkg = args["packageName"] as String
                        val cat = args["category"] as String
                        s.setAppCategory(pkg, cat)
                        syncScreenTimeOnly(app, force = true)
                    }
                    else -> s.write(app, method, args)
                }
                when (method) {
                    "start" -> if (args["isBreak"] != true) FocusAudio.resumeFromTimer(app)
                    "resume" -> FocusAudio.resumeFromTimer(app)
                    "pause", "stop", "discard" -> FocusAudio.pauseFromTimer()
                }
                val rows = s.rows()
                val live = rows.firstOrNull { it["end"] == null }
                val snapshot = s.snapshot(app, rows, live)
                refreshSurface(app, s, rows, live)
                ui.post {
                    result?.success(snapshot)
                    if (result == null && method != "read" && method != "syncScreenTime") {
                        onChange?.invoke()
                    }
                }
            } catch (e: Exception) {
                ui.post { result?.error("storage", e.message, null) }
                if (result == null) {
                    android.util.Log.e("Still", "Widget action failed", e)
                    runCatching {
                        store?.let {
                            val r = it.rows()
                            refreshSurface(app, it, r, r.firstOrNull { row -> row["end"] == null })
                        }
                    }
                    ui.post {
                        android.widget.Toast.makeText(
                            app,
                            "Open Still to check your timer.",
                            android.widget.Toast.LENGTH_SHORT
                        ).show()
                    }
                }
            } finally {
                finish?.invoke()
            }
        }
    }

    fun screenAppsForRange(
        context: Context,
        fromDateKey: String,
        toDateKey: String,
        result: MethodChannel.Result
    ) {
        val app = context.applicationContext
        executor.execute {
            try {
                val s = db(app)
                val apps = s.aggregatedApps(fromDateKey, toDateKey)
                ui.post { result.success(apps) }
            } catch (e: Exception) {
                ui.post { result.error("screentime", e.message, null) }
            }
        }
    }

    fun appIcons(
        context: Context,
        packages: List<String>,
        result: MethodChannel.Result
    ) {
        val app = context.applicationContext
        executor.execute {
            try {
                val icons = ScreenTime.loadAppIcons(app, packages)
                ui.post { result.success(icons) }
            } catch (_: Exception) {
                ui.post { result.success(emptyMap<String, ByteArray>()) }
            }
        }
    }

    fun exportJson(context: Context, uri: Uri, result: MethodChannel.Result) {
        val app = context.applicationContext
        executor.execute {
            try {
                val s = db(app)
                val rows = s.rows()
                val topics = s.topics()
                val screenDays = s.screenDays()
                val screenApps = s.allScreenApps()
                val rules = s.appRules()
                val settings = s.settingsMap()
                val payload = BackupCodec.toJson(rows, topics, screenDays, screenApps, rules, settings)
                app.contentResolver.openOutputStream(uri)?.use { out ->
                    OutputStreamWriter(out, Charsets.UTF_8).use { writer ->
                        writer.write(payload)
                    }
                } ?: error("Could not open destination file.")
                val backupAt = System.currentTimeMillis()
                s.saveSetting("last_backup_at", backupAt.toString())
                val live = rows.firstOrNull { it["end"] == null }
                val snapshot = s.snapshot(app, rows, live)
                ui.post {
                    result.success(
                        mapOf(
                            "cancelled" to false,
                            "sessionsCount" to rows.size,
                            "topicsCount" to topics.size,
                            "lastBackupAt" to backupAt,
                            "state" to snapshot
                        )
                    )
                }
            } catch (e: Exception) {
                ui.post { result.error("export", e.message, null) }
            }
        }
    }

    fun exportCsv(context: Context, uri: Uri, result: MethodChannel.Result) {
        val app = context.applicationContext
        executor.execute {
            try {
                val s = db(app)
                val rows = s.rows()
                val csv = BackupCodec.toCsv(rows)
                app.contentResolver.openOutputStream(uri)?.use { out ->
                    OutputStreamWriter(out, Charsets.UTF_8).use { writer ->
                        writer.write(csv)
                    }
                } ?: error("Could not open destination file.")
                ui.post {
                    result.success(
                        mapOf(
                            "cancelled" to false,
                            "sessionsCount" to rows.size
                        )
                    )
                }
            } catch (e: Exception) {
                ui.post { result.error("export", e.message, null) }
            }
        }
    }

    fun previewImportJson(context: Context, uri: Uri, result: MethodChannel.Result) {
        val app = context.applicationContext
        executor.execute {
            try {
                val content = app.contentResolver.openInputStream(uri)?.use { input ->
                    BufferedReader(InputStreamReader(input, Charsets.UTF_8)).readText()
                } ?: error("Could not read selected file.")
                val s = db(app)
                val preview = s.previewImport(content)
                pendingImportJson = content
                ui.post {
                    result.success(
                        mapOf(
                            "cancelled" to false,
                            "topicsCount" to preview["topicsCount"],
                            "newTopicsCount" to preview["newTopicsCount"],
                            "sessionsCount" to preview["sessionsCount"],
                            "newSessionsCount" to preview["newSessionsCount"],
                            "skippedSessionsCount" to preview["skippedSessionsCount"],
                            "screenDaysCount" to preview["screenDaysCount"]
                        )
                    )
                }
            } catch (e: Exception) {
                pendingImportJson = null
                ui.post { result.error("import", e.message ?: "Invalid backup file.", null) }
            }
        }
    }

    fun confirmImportJson(context: Context, result: MethodChannel.Result) {
        val app = context.applicationContext
        executor.execute {
            try {
                val content = pendingImportJson ?: error("No backup file selected.")
                pendingImportJson = null
                val s = db(app)
                val summary = s.importJson(content)
                val rows = s.rows()
                val live = rows.firstOrNull { it["end"] == null }
                val snapshot = s.snapshot(app, rows, live)
                refreshSurface(app, s, rows, live)
                ui.post {
                    result.success(
                        mapOf(
                            "cancelled" to false,
                            "importedTopics" to summary.first,
                            "importedSessions" to summary.second,
                            "skippedSessions" to summary.third,
                            "state" to snapshot
                        )
                    )
                }
            } catch (e: Exception) {
                ui.post { result.error("import", e.message ?: "Could not restore backup.", null) }
            }
        }
    }

    fun importJsonDirect(context: Context, uri: Uri, result: MethodChannel.Result) {
        val app = context.applicationContext
        executor.execute {
            try {
                val content = app.contentResolver.openInputStream(uri)?.use { input ->
                    BufferedReader(InputStreamReader(input, Charsets.UTF_8)).readText()
                } ?: error("Could not read selected file.")
                val s = db(app)
                val summary = s.importJson(content)
                val rows = s.rows()
                val live = rows.firstOrNull { it["end"] == null }
                val snapshot = s.snapshot(app, rows, live)
                refreshSurface(app, s, rows, live)
                ui.post {
                    result.success(
                        mapOf(
                            "cancelled" to false,
                            "importedTopics" to summary.first,
                            "importedSessions" to summary.second,
                            "skippedSessions" to summary.third,
                            "state" to snapshot
                        )
                    )
                }
            } catch (e: Exception) {
                ui.post { result.error("import", e.message ?: "Invalid backup file.", null) }
            }
        }
    }

    fun mergeCloudJson(
        context: Context,
        jsonRaw: String,
        cloudUserId: String,
        result: MethodChannel.Result
    ) {
        val app = context.applicationContext
        executor.execute {
            try {
                val s = db(app)
                val summary = s.importJson(jsonRaw)
                s.saveSetting("last_cloud_sync_at", System.currentTimeMillis().toString())
                if (cloudUserId.isNotEmpty()) {
                    s.saveSetting("last_cloud_user_id", cloudUserId)
                }
                val rows = s.rows()
                val live = rows.firstOrNull { it["end"] == null }
                val snapshot = s.snapshot(app, rows, live)
                refreshSurface(app, s, rows, live)
                ui.post {
                    result.success(
                        mapOf(
                            "importedTopics" to summary.first,
                            "importedSessions" to summary.second,
                            "skippedSessions" to summary.third,
                            "state" to snapshot
                        )
                    )
                }
            } catch (e: Exception) {
                ui.post { result.error("cloud_sync", e.message ?: "Could not merge cloud data.", null) }
            }
        }
    }

    fun resetLocalUserData(
        context: Context,
        includeScreen: Boolean,
        result: MethodChannel.Result
    ) {
        val app = context.applicationContext
        executor.execute {
            try {
                val s = db(app)
                s.clearUserData(includeScreen)
                val rows = s.rows()
                val snapshot = s.snapshot(app, rows, null)
                refreshSurface(app, s, rows, null)
                ui.post { result.success(snapshot) }
            } catch (e: Exception) {
                ui.post { result.error("reset", e.message ?: "Could not clear local data.", null) }
            }
        }
    }
}

class MainActivity : FlutterActivity() {
    companion object {
        private const val REQ_EXPORT_JSON = 4101
        private const val REQ_EXPORT_CSV = 4102
        private const val REQ_IMPORT_JSON = 4103
        private const val REQ_PREVIEW_IMPORT = 4105
        private const val REQ_NOTIF_PERM = 4104
    }

    private var pendingBackupResult: MethodChannel.Result? = null
    private var pendingBackupRequest: Int = 0

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "still/log")
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "exportJson" -> launchDocumentPicker(REQ_EXPORT_JSON, result)
                "exportCsv" -> launchDocumentPicker(REQ_EXPORT_CSV, result)
                "importJson" -> launchDocumentPicker(REQ_IMPORT_JSON, result)
                "previewImportJson" -> launchDocumentPicker(REQ_PREVIEW_IMPORT, result)
                "confirmImportJson" -> Logbook.confirmImportJson(this, result)
                "mergeCloudJson" -> {
                    val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                    val jsonRaw = args["json"] as? String ?: "{}"
                    val cloudUserId = args["cloudUserId"] as? String ?: ""
                    Logbook.mergeCloudJson(this, jsonRaw, cloudUserId, result)
                }
                "resetLocalUserData" -> {
                    val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                    val includeScreen = args["includeScreen"] == true
                    Logbook.resetLocalUserData(this, includeScreen, result)
                }
                "openUsageSettings" -> {
                    ScreenTime.openUsageSettings(this)
                    result.success(true)
                }
                "openAppInfoSettings" -> {
                    openAppDetailsSettings()
                    result.success(true)
                }
                "requestNotificationPermission" -> {
                    requestNotificationsIfNeeded()
                    result.success(true)
                }
                "openNotificationSettings" -> {
                    openAppNotificationSettings()
                    result.success(true)
                }
                "openExactAlarmSettings" -> {
                    openExactAlarmSettings()
                    result.success(true)
                }
                "installUpdateApk" -> {
                    val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                    val rawUrl = args["url"] as? String ?: ""
                    downloadAndInstallUpdate(rawUrl, channel, result)
                }
                "screenAppsForRange" -> {
                    val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                    val fromKey = args["fromDateKey"] as? String ?: "0000-00-00"
                    val toKey = args["toDateKey"] as? String ?: "9999-12-31"
                    Logbook.screenAppsForRange(this, fromKey, toKey, result)
                }
                "getAppIcons" -> {
                    val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                    val pkgs = (args["packages"] as? List<*>)?.filterIsInstance<String>() ?: emptyList()
                    Logbook.appIcons(this, pkgs, result)
                }
                "audioState" -> result.success(FocusAudio.stateMap())
                "audioPlay" -> {
                    val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                    val trackId = args["trackId"] as? String
                    val vol = (args["volume"] as? Number)?.toFloat()
                    result.success(FocusAudio.play(this, trackId, vol))
                }
                "audioPause" -> result.success(FocusAudio.pause())
                "audioVolume" -> {
                    val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                    val vol = (args["volume"] as? Number)?.toFloat() ?: 0.7f
                    result.success(FocusAudio.setVolume(vol))
                }
                "audioSyncTimer" -> {
                    val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any>()
                    val enabled = args["enabled"] != false
                    result.success(FocusAudio.setSyncWithTimer(enabled))
                }
                else -> Logbook.change(
                    this,
                    call.method,
                    call.arguments as? Map<*, *> ?: emptyMap<String, Any>(),
                    result
                )
            }
        }
        Logbook.onChange = { channel.invokeMethod("changed", null) }
    }

    private fun requestNotificationsIfNeeded() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            openAppNotificationSettings()
            return
        }
        if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQ_NOTIF_PERM)
        } else {
            openAppNotificationSettings()
        }
    }

    private fun openAppDetailsSettings() {
        val intent = Intent(
            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
            Uri.fromParts("package", packageName, null)
        ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        startActivity(intent)
    }

    private fun openAppNotificationSettings() {
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
        } else {
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null))
        }
        startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
    }

    private fun openExactAlarmSettings() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val intent = Intent(
                Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                Uri.fromParts("package", packageName, null)
            ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            runCatching { startActivity(intent) }.onFailure { openAppNotificationSettings() }
        } else {
            openAppNotificationSettings()
        }
    }

    private fun downloadAndInstallUpdate(
        rawUrl: String,
        channel: MethodChannel,
        result: MethodChannel.Result
    ) {
        if (!rawUrl.startsWith("https://github.com/notkoushik/still/")) {
            result.error("invalid_url", "Untrusted update URL.", null)
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !packageManager.canRequestPackageInstalls()) {
            val permIntent = Intent(
                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                Uri.parse("package:$packageName")
            ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(permIntent)
            result.success(mapOf("started" to false, "needsPermission" to true))
            return
        }

        val ui = Handler(Looper.getMainLooper())
        val updatesDir = File(cacheDir, "updates").apply { mkdirs() }
        val apkFile = File(updatesDir, "still-update.apk")

        Executors.newSingleThreadExecutor().execute {
            try {
                if (apkFile.exists()) apkFile.delete()
                var currentUrl = rawUrl
                var conn: HttpURLConnection? = null
                var redirects = 0
                while (redirects < 8) {
                    val c = (URL(currentUrl).openConnection() as HttpURLConnection).apply {
                        instanceFollowRedirects = false
                        connectTimeout = 15_000
                        readTimeout = 30_000
                        setRequestProperty("User-Agent", "Still-Android-Updater")
                    }
                    val code = c.responseCode
                    if (code in 300..399) {
                        val loc = c.getHeaderField("Location")
                        c.disconnect()
                        if (loc.isNullOrBlank()) throw IllegalStateException("Empty redirect location")
                        currentUrl = URL(URL(currentUrl), loc).toString()
                        redirects++
                        continue
                    }
                    conn = c
                    break
                }

                val activeConn = conn ?: throw IllegalStateException("Too many redirects")
                try {
                    if (activeConn.responseCode != HttpURLConnection.HTTP_OK) {
                        throw IllegalStateException("HTTP ${activeConn.responseCode} while fetching update")
                    }
                    val total = activeConn.contentLengthLong
                    var downloaded = 0L
                    var lastPct = -1
                    activeConn.inputStream.use { input ->
                        FileOutputStream(apkFile).use { out ->
                            val buf = ByteArray(16 * 1024)
                            while (true) {
                                val n = input.read(buf)
                                if (n <= 0) break
                                out.write(buf, 0, n)
                                downloaded += n
                                if (total > 0) {
                                    val pct = ((downloaded * 100) / total).toInt().coerceIn(0, 100)
                                    if (pct != lastPct && (pct % 2 == 0 || pct == 100)) {
                                        lastPct = pct
                                        ui.post {
                                            channel.invokeMethod(
                                                "updateDownloadProgress",
                                                mapOf("progress" to (downloaded.toDouble() / total.toDouble()))
                                            )
                                        }
                                    }
                                }
                            }
                        }
                    }
                } finally {
                    activeConn.disconnect()
                }

                val contentUri = FileProvider.getUriForFile(
                    this,
                    "$packageName.fileprovider",
                    apkFile
                )
                val installIntent = Intent(Intent.ACTION_VIEW).apply {
                    setDataAndType(contentUri, "application/vnd.android.package-archive")
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                ui.post {
                    startActivity(installIntent)
                    result.success(mapOf("started" to true, "needsPermission" to false))
                }
            } catch (e: Exception) {
                ui.post {
                    result.error("update_download", e.message ?: "Failed to download update APK.", null)
                }
            }
        }
    }

    private fun launchDocumentPicker(requestCode: Int, result: MethodChannel.Result) {
        if (pendingBackupResult != null) {
            result.error("busy", "Another file operation is already open.", null)
            return
        }
        val stamp = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
        val intent = when (requestCode) {
            REQ_EXPORT_JSON -> Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = "application/json"
                putExtra(Intent.EXTRA_TITLE, "still-backup-$stamp.json")
            }
            REQ_EXPORT_CSV -> Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = "text/csv"
                putExtra(Intent.EXTRA_TITLE, "still-sessions-$stamp.csv")
            }
            else -> Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = "*/*"
                putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("application/json", "text/plain"))
            }
        }
        pendingBackupResult = result
        pendingBackupRequest = requestCode
        @Suppress("DEPRECATION")
        startActivityForResult(intent, requestCode)
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == pendingBackupRequest && pendingBackupResult != null) {
            val result = pendingBackupResult!!
            pendingBackupResult = null
            pendingBackupRequest = 0
            val uri = data?.data
            if (resultCode != Activity.RESULT_OK || uri == null) {
                result.success(mapOf("cancelled" to true))
                return
            }
            when (requestCode) {
                REQ_EXPORT_JSON -> Logbook.exportJson(this, uri, result)
                REQ_EXPORT_CSV -> Logbook.exportCsv(this, uri, result)
                REQ_IMPORT_JSON -> Logbook.importJsonDirect(this, uri, result)
                REQ_PREVIEW_IMPORT -> Logbook.previewImportJson(this, uri, result)
            }
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        Logbook.onChange = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}

internal typealias Row = Map<String, Any?>

private object BackupCodec {
    fun toJson(
        rows: List<Row>,
        topics: List<Row>,
        screenDays: List<Row>,
        screenApps: List<Row>,
        appRules: Map<String, String>,
        settings: Map<String, String>
    ): String {
        val root = JSONObject()
        root.put("version", 5)
        root.put("exportedAt", System.currentTimeMillis())

        val topicsArr = JSONArray()
        for (t in topics) {
            topicsArr.put(JSONObject().apply {
                put("id", t["id"])
                put("name", t["name"])
                put("kind", t["kind"])
                put("color", t["color"])
                put("goalMinutes", t["goalMinutes"])
                put("archived", t["archived"])
                put("pinned", t["pinned"] == true)
                put("createdAt", t["createdAt"])
            })
        }
        root.put("topics", topicsArr)

        val sessionsArr = JSONArray()
        for (s in rows) {
            sessionsArr.put(JSONObject().apply {
                put("id", s["id"])
                put("kind", s["kind"])
                put("title", s["title"])
                put("nextStep", s["nextStep"] ?: "")
                put("start", s["start"])
                put("end", s["end"] ?: JSONObject.NULL)
                put("topicId", s["topicId"] ?: JSONObject.NULL)
                put("focus", s["focus"] ?: JSONObject.NULL)
                put("screenMs", s["screenMs"] ?: JSONObject.NULL)
                put("unlocks", s["unlocks"] ?: JSONObject.NULL)
                put("mode", s["mode"] ?: "stopwatch")
                put("targetMs", s["targetMs"] ?: JSONObject.NULL)
                put("breakMs", s["breakMs"] ?: JSONObject.NULL)
                put("isBreak", s["isBreak"] == true)
                put("isManual", s["isManual"] == true)
                put("pausedAt", s["pausedAt"] ?: JSONObject.NULL)
                put("accumulatedMs", s["accumulatedMs"] ?: 0L)

                @Suppress("UNCHECKED_CAST")
                val segs = s["segments"] as? List<Map<String, Any?>> ?: emptyList()
                val segsArr = JSONArray()
                for (seg in segs) {
                    segsArr.put(JSONObject().apply {
                        put("start", seg["start"])
                        put("end", seg["end"] ?: JSONObject.NULL)
                    })
                }
                put("segments", segsArr)
            })
        }
        root.put("sessions", sessionsArr)

        val daysArr = JSONArray()
        for (d in screenDays) {
            daysArr.put(JSONObject().apply {
                put("dateKey", d["dateKey"])
                put("totalMs", d["totalMs"])
                put("productiveMs", d["productiveMs"])
                put("distractionMs", d["distractionMs"])
                put("neutralMs", d["neutralMs"])
                put("unlocks", d["unlocks"])
                put("longestIdleMs", d["longestIdleMs"])
                put("hourlyMs", JSONArray((d["hourlyMs"] as? List<*>) ?: List(24) { 0L }))
                put("syncedAt", d["syncedAt"])
            })
        }
        root.put("screenDays", daysArr)

        val appsArr = JSONArray()
        for (a in screenApps) {
            appsArr.put(JSONObject().apply {
                put("dateKey", a["dateKey"])
                put("packageName", a["packageName"])
                put("appName", a["appName"])
                put("category", a["category"])
                put("durationMs", a["durationMs"])
                put("opens", a["opens"])
            })
        }
        root.put("screenApps", appsArr)

        val rulesObj = JSONObject()
        for ((pkg, cat) in appRules) rulesObj.put(pkg, cat)
        root.put("appRules", rulesObj)

        val settingsObj = JSONObject()
        for ((k, v) in settings) {
            if (k != "last_backup_at") settingsObj.put(k, v)
        }
        root.put("settings", settingsObj)

        return root.toString(2)
    }

    fun toCsv(rows: List<Row>): String {
        val fmt = SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.US)
        val sb = StringBuilder()
        sb.append("id,kind,mode,entry_type,is_break,topic,note,next_step,start,end,active_minutes,focus,phone_minutes,unlocks\n")
        for (s in rows) {
            val id = s["id"]
            val kind = s["kind"] as String
            val mode = s["mode"] as? String ?: "stopwatch"
            val entryType = if (s["isManual"] == true) "manual" else "timed"
            val isBreak = if (s["isBreak"] == true) "yes" else "no"
            val topic = (s["topicName"] as? String).orEmpty()
            val note = (s["title"] as? String).orEmpty()
            val nextStep = (s["nextStep"] as? String).orEmpty()
            val startMs = s["start"] as Long
            val endMs = s["end"] as? Long
            val startStr = fmt.format(Date(startMs))
            val endStr = if (endMs != null) fmt.format(Date(endMs)) else ""
            val activeMs = (s["accumulatedMs"] as? Number)?.toLong() ?: (endMs?.minus(startMs) ?: 0L)
            val durationMin = if (endMs != null) {
                String.format(Locale.US, "%.1f", activeMs.coerceAtLeast(0L) / 60000.0)
            } else ""
            val focus = when ((s["focus"] as? Number)?.toInt()) {
                3 -> "Deep"
                2 -> "Steady"
                1 -> "Scattered"
                else -> ""
            }
            val phoneMin = (s["screenMs"] as? Number)?.let {
                String.format(Locale.US, "%.1f", it.toLong() / 60000.0)
            } ?: ""
            val unlocks = (s["unlocks"] as? Number)?.toInt()?.toString() ?: ""
            sb.append(id).append(',')
                .append(csvCell(kind)).append(',')
                .append(csvCell(mode)).append(',')
                .append(entryType).append(',')
                .append(isBreak).append(',')
                .append(csvCell(topic)).append(',')
                .append(csvCell(note)).append(',')
                .append(csvCell(nextStep)).append(',')
                .append(csvCell(startStr)).append(',')
                .append(csvCell(endStr)).append(',')
                .append(durationMin).append(',')
                .append(csvCell(focus)).append(',')
                .append(phoneMin).append(',')
                .append(unlocks).append('\n')
        }
        return sb.toString()
    }

    private fun csvCell(raw: String): String {
        val needsQuote = raw.contains(',') || raw.contains('"') || raw.contains('\n') || raw.contains('\r')
        if (!needsQuote) return raw
        return "\"${raw.replace("\"", "\"\"")}\""
    }
}

private class Store(ctx: Context) : SQLiteOpenHelper(ctx, "still.db", null, 6) {
    override fun onCreate(db: SQLiteDatabase) {
        db.execSQL(
            """CREATE TABLE topics (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                name TEXT NOT NULL,
                kind TEXT NOT NULL,
                color INTEGER NOT NULL,
                goal_minutes INTEGER NOT NULL DEFAULT 0,
                archived INTEGER NOT NULL DEFAULT 0,
                pinned INTEGER NOT NULL DEFAULT 0,
                created_at INTEGER NOT NULL
            )"""
        )
        db.execSQL(
            """CREATE TABLE sessions (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                kind TEXT NOT NULL,
                title TEXT NOT NULL,
                since INTEGER NOT NULL,
                until_ms INTEGER,
                topic_id INTEGER,
                focus INTEGER,
                screen_ms INTEGER,
                unlocks INTEGER,
                mode TEXT NOT NULL DEFAULT 'stopwatch',
                target_ms INTEGER,
                break_ms INTEGER,
                is_break INTEGER NOT NULL DEFAULT 0,
                paused_at INTEGER,
                accumulated_ms INTEGER NOT NULL DEFAULT 0,
                next_step TEXT NOT NULL DEFAULT '',
                is_manual INTEGER NOT NULL DEFAULT 0,
                CHECK(until_ms IS NULL OR until_ms >= since)
            )"""
        )
        db.execSQL("CREATE INDEX idx_sessions_since ON sessions(since DESC)")
        db.execSQL("CREATE INDEX idx_sessions_topic ON sessions(topic_id)")

        createSegmentsTable(db)
        createScreenTables(db)
        createSettingsTable(db)
    }

    private fun createSegmentsTable(db: SQLiteDatabase) {
        db.execSQL(
            """CREATE TABLE IF NOT EXISTS session_segments (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                session_id INTEGER NOT NULL,
                since INTEGER NOT NULL,
                until_ms INTEGER,
                CHECK(until_ms IS NULL OR until_ms >= since)
            )"""
        )
        db.execSQL("CREATE INDEX IF NOT EXISTS idx_segments_session ON session_segments(session_id)")
    }

    private fun createScreenTables(db: SQLiteDatabase) {
        db.execSQL(
            """CREATE TABLE IF NOT EXISTS daily_screen_time (
                date_key TEXT PRIMARY KEY,
                total_ms INTEGER NOT NULL,
                productive_ms INTEGER NOT NULL,
                distraction_ms INTEGER NOT NULL,
                neutral_ms INTEGER NOT NULL,
                unlocks INTEGER NOT NULL,
                longest_idle_ms INTEGER NOT NULL DEFAULT 0,
                hourly_ms TEXT NOT NULL DEFAULT '',
                synced_at INTEGER NOT NULL
            )"""
        )
        db.execSQL(
            """CREATE TABLE IF NOT EXISTS daily_app_usage (
                date_key TEXT NOT NULL,
                package_name TEXT NOT NULL,
                app_name TEXT NOT NULL,
                category TEXT NOT NULL,
                duration_ms INTEGER NOT NULL,
                opens INTEGER NOT NULL DEFAULT 0,
                PRIMARY KEY (date_key, package_name)
            )"""
        )
        db.execSQL(
            """CREATE TABLE IF NOT EXISTS app_rules (
                package_name TEXT PRIMARY KEY,
                category TEXT NOT NULL
            )"""
        )
        db.execSQL("CREATE INDEX IF NOT EXISTS idx_daily_app_date ON daily_app_usage(date_key)")
    }

    private fun createSettingsTable(db: SQLiteDatabase) {
        db.execSQL(
            """CREATE TABLE IF NOT EXISTS kv_settings (
                key TEXT PRIMARY KEY,
                value TEXT NOT NULL
            )"""
        )
    }

    override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) {
        if (oldVersion < 2) {
            db.execSQL(
                """CREATE TABLE IF NOT EXISTS topics (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    name TEXT NOT NULL,
                    kind TEXT NOT NULL,
                    color INTEGER NOT NULL,
                    goal_minutes INTEGER NOT NULL DEFAULT 0,
                    archived INTEGER NOT NULL DEFAULT 0,
                    created_at INTEGER NOT NULL
                )"""
            )
            db.execSQL("ALTER TABLE sessions ADD COLUMN topic_id INTEGER")
            db.execSQL("ALTER TABLE sessions ADD COLUMN focus INTEGER")
            db.execSQL("CREATE INDEX IF NOT EXISTS idx_sessions_since ON sessions(since DESC)")
            db.execSQL("CREATE INDEX IF NOT EXISTS idx_sessions_topic ON sessions(topic_id)")
        }
        if (oldVersion < 3) {
            db.execSQL("ALTER TABLE sessions ADD COLUMN screen_ms INTEGER")
            db.execSQL("ALTER TABLE sessions ADD COLUMN unlocks INTEGER")
            createScreenTables(db)
        }
        if (oldVersion < 4) {
            db.execSQL("ALTER TABLE sessions ADD COLUMN mode TEXT NOT NULL DEFAULT 'stopwatch'")
            db.execSQL("ALTER TABLE sessions ADD COLUMN target_ms INTEGER")
            db.execSQL("ALTER TABLE sessions ADD COLUMN break_ms INTEGER")
            db.execSQL("ALTER TABLE sessions ADD COLUMN is_break INTEGER NOT NULL DEFAULT 0")
            db.execSQL("ALTER TABLE sessions ADD COLUMN paused_at INTEGER")
            db.execSQL("ALTER TABLE sessions ADD COLUMN accumulated_ms INTEGER NOT NULL DEFAULT 0")
            createSegmentsTable(db)
            db.execSQL(
                """INSERT INTO session_segments(session_id, since, until_ms)
                   SELECT id, since, until_ms FROM sessions"""
            )
            db.execSQL(
                """UPDATE sessions
                   SET accumulated_ms = CASE
                     WHEN until_ms IS NOT NULL THEN MAX(0, until_ms - since)
                     ELSE 0
                   END"""
            )
        }
        if (oldVersion < 5) {
            db.execSQL("ALTER TABLE topics ADD COLUMN pinned INTEGER NOT NULL DEFAULT 0")
            db.execSQL("ALTER TABLE sessions ADD COLUMN next_step TEXT NOT NULL DEFAULT ''")
            db.execSQL("ALTER TABLE sessions ADD COLUMN is_manual INTEGER NOT NULL DEFAULT 0")
            createSettingsTable(db)
        }
        if (oldVersion < 6) {
            db.execSQL("ALTER TABLE daily_screen_time ADD COLUMN hourly_ms TEXT NOT NULL DEFAULT ''")
        }
    }

    fun settingsMap(): Map<String, String> {
        val map = mutableMapOf<String, String>()
        readableDatabase.rawQuery("SELECT key, value FROM kv_settings", null).use { c ->
            while (c.moveToNext()) {
                map[c.getString(0)] = c.getString(1)
            }
        }
        return map
    }

    fun saveSetting(key: String, value: String) {
        val cv = ContentValues().apply {
            put("key", key)
            put("value", value)
        }
        writableDatabase.insertWithOnConflict("kv_settings", null, cv, SQLiteDatabase.CONFLICT_REPLACE)
    }

    fun snapshot(context: Context, rows: List<Row>, live: Row?): Map<String, Any?> {
        val now = System.currentTimeMillis()
        val todayKey = ScreenTime.dateKeyFor(now)
        val settings = settingsMap()
        val suggestedTrimAt = if (
            live != null &&
            live["pausedAt"] == null &&
            (live["mode"] as? String ?: "stopwatch") == "stopwatch"
        ) {
            val activeStart = (live["activeStart"] as? Number)?.toLong() ?: (live["start"] as Long)
            ScreenTime.suggestTrimTimestamp(context, activeStart, now)
        } else {
            null
        }
        val notificationsGranted = hasNotificationsPermission(context)
        val exactAlarmsGranted = hasExactAlarmPermission(context)
        val (pkgVersion, pkgBuild) = readAppVersion(context)
        return mapOf(
            "appVersion" to pkgVersion,
            "appBuild" to pkgBuild,
            "sessions" to rows,
            "topics" to topics(),
            "hasUsagePermission" to ScreenTime.hasPermission(context),
            "permissions" to mapOf(
                "usageAccess" to ScreenTime.hasPermission(context),
                "notifications" to notificationsGranted,
                "exactAlarms" to exactAlarmsGranted
            ),
            "screenDays" to screenDays(),
            "todayApps" to aggregatedApps(todayKey, todayKey),
            "suggestedTrimAt" to suggestedTrimAt,
            "audio" to FocusAudio.stateMap(),
            "settings" to mapOf(
                "studyDayHour" to (settings["study_day_hour"]?.toIntOrNull() ?: 0),
                "forgottenMinutes" to (settings["forgotten_minutes"]?.toIntOrNull() ?: 180),
                "hideWidgetNotes" to (settings["hide_widget_notes"] == "1"),
                "lastBackupAt" to settings["last_backup_at"]?.toLongOrNull(),
                "cloudUrl" to (settings["supabase_url"] ?: ""),
                "cloudKey" to (settings["supabase_key"] ?: ""),
                "cloudSyncScreen" to (settings["cloud_sync_screen"] != "0"),
                "lastCloudSyncAt" to settings["last_cloud_sync_at"]?.toLongOrNull(),
                "lastCloudUserId" to (settings["last_cloud_user_id"] ?: ""),
                "profileName" to (settings["profile_name"] ?: ""),
                "profileRole" to (settings["profile_role"] ?: ""),
                "dailyGoalMinutes" to (settings["daily_goal_minutes"]?.toIntOrNull() ?: 120),
                "avatarColor" to (settings["avatar_color"]?.toLongOrNull() ?: 0xFF2C7BE5L)
            )
        )
    }

    private fun readAppVersion(context: Context): Pair<String, Int> = runCatching {
        val info = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            context.packageManager.getPackageInfo(
                context.packageName,
                PackageManager.PackageInfoFlags.of(0)
            )
        } else {
            @Suppress("DEPRECATION")
            context.packageManager.getPackageInfo(context.packageName, 0)
        }
        val code = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.longVersionCode.toInt()
        } else {
            @Suppress("DEPRECATION")
            info.versionCode
        }
        Pair(info.versionName ?: "0.3.0", code)
    }.getOrDefault(Pair("0.3.0", 3))

    private fun hasNotificationsPermission(context: Context): Boolean {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (!nm.areNotificationsEnabled()) return false
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
    }

    private fun hasExactAlarmPermission(context: Context): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            am.canScheduleExactAlarms()
        } else {
            true
        }
    }

    fun clearUserData(includeScreen: Boolean) {
        val db = writableDatabase
        db.beginTransaction()
        try {
            db.delete("session_segments", null, null)
            db.delete("sessions", null, null)
            db.delete("topics", null, null)
            if (includeScreen) {
                db.delete("daily_app_usage", null, null)
                db.delete("daily_screen_time", null, null)
            }
            db.delete("kv_settings", "key IN (?, ?, ?, ?, ?, ?)", arrayOf(
                "last_cloud_sync_at",
                "last_cloud_user_id",
                "profile_name",
                "profile_role",
                "daily_goal_minutes",
                "avatar_color"
            ))
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
    }

    private fun segmentsBySession(): Map<Long, List<Map<String, Any?>>> {
        val map = mutableMapOf<Long, MutableList<Map<String, Any?>>>()
        readableDatabase.rawQuery(
            "SELECT session_id, since, until_ms FROM session_segments ORDER BY since ASC, id ASC",
            null
        ).use { c ->
            while (c.moveToNext()) {
                val sid = c.getLong(0)
                val seg = mapOf(
                    "start" to c.getLong(1),
                    "end" to if (c.isNull(2)) null else c.getLong(2)
                )
                map.getOrPut(sid) { mutableListOf() }.add(seg)
            }
        }
        return map
    }

    fun rows(): List<Row> {
        val segMap = segmentsBySession()
        val rows = mutableListOf<Row>()
        readableDatabase.rawQuery(
            """SELECT s.id, s.kind, s.title, s.since, s.until_ms, s.topic_id, s.focus,
                      t.name, t.color, s.screen_ms, s.unlocks,
                      s.mode, s.target_ms, s.break_ms, s.is_break, s.paused_at, s.accumulated_ms,
                      s.next_step, s.is_manual
               FROM sessions s
               LEFT JOIN topics t ON s.topic_id = t.id
               ORDER BY s.since DESC, s.id DESC""",
            null
        ).use { c ->
            while (c.moveToNext()) {
                val sid = c.getLong(0)
                val since = c.getLong(3)
                val segs = segMap[sid] ?: emptyList()
                val activeStart = segs.lastOrNull { it["end"] == null }?.get("start") as? Long
                    ?: segs.lastOrNull()?.get("start") as? Long
                    ?: since
                rows.add(
                    mapOf(
                        "id" to sid,
                        "kind" to c.getString(1),
                        "title" to c.getString(2),
                        "start" to since,
                        "end" to if (c.isNull(4)) null else c.getLong(4),
                        "topicId" to if (c.isNull(5)) null else c.getLong(5),
                        "focus" to if (c.isNull(6)) null else c.getInt(6),
                        "topicName" to if (c.isNull(7)) null else c.getString(7),
                        "topicColor" to if (c.isNull(8)) null else c.getLong(8),
                        "screenMs" to if (c.isNull(9)) null else c.getLong(9),
                        "unlocks" to if (c.isNull(10)) null else c.getInt(10),
                        "mode" to c.getString(11),
                        "targetMs" to if (c.isNull(12)) null else c.getLong(12),
                        "breakMs" to if (c.isNull(13)) null else c.getLong(13),
                        "isBreak" to (c.getInt(14) != 0),
                        "pausedAt" to if (c.isNull(15)) null else c.getLong(15),
                        "accumulatedMs" to c.getLong(16),
                        "nextStep" to c.getString(17),
                        "isManual" to (c.getInt(18) != 0),
                        "activeStart" to activeStart,
                        "segments" to segs
                    )
                )
            }
        }
        return rows
    }

    fun topics(): List<Row> {
        val list = mutableListOf<Row>()
        readableDatabase.rawQuery(
            """SELECT id, name, kind, color, goal_minutes, archived, pinned, created_at
               FROM topics
               ORDER BY archived ASC, pinned DESC, name COLLATE NOCASE ASC""",
            null
        ).use { c ->
            while (c.moveToNext()) {
                list.add(
                    mapOf(
                        "id" to c.getLong(0),
                        "name" to c.getString(1),
                        "kind" to c.getString(2),
                        "color" to c.getLong(3),
                        "goalMinutes" to c.getInt(4),
                        "archived" to (c.getInt(5) != 0),
                        "pinned" to (c.getInt(6) != 0),
                        "createdAt" to c.getLong(7)
                    )
                )
            }
        }
        return list
    }

    fun appRules(): Map<String, String> {
        val map = mutableMapOf<String, String>()
        readableDatabase.rawQuery("SELECT package_name, category FROM app_rules", null).use { c ->
            while (c.moveToNext()) {
                map[c.getString(0)] = c.getString(1)
            }
        }
        return map
    }

    fun screenDays(): List<Row> {
        val list = mutableListOf<Row>()
        readableDatabase.rawQuery(
            """SELECT date_key, total_ms, productive_ms, distraction_ms, neutral_ms,
                      unlocks, longest_idle_ms, synced_at, hourly_ms
               FROM daily_screen_time
               ORDER BY date_key DESC""",
            null
        ).use { c ->
            while (c.moveToNext()) {
                val rawHourly = c.getString(8).orEmpty()
                val hourly = parseHourlyMs(rawHourly)
                list.add(
                    mapOf(
                        "dateKey" to c.getString(0),
                        "totalMs" to c.getLong(1),
                        "productiveMs" to c.getLong(2),
                        "distractionMs" to c.getLong(3),
                        "neutralMs" to c.getLong(4),
                        "unlocks" to c.getInt(5),
                        "longestIdleMs" to c.getLong(6),
                        "syncedAt" to c.getLong(7),
                        "hourlyMs" to hourly
                    )
                )
            }
        }
        return list
    }

    private fun parseHourlyMs(raw: String): List<Long> {
        if (raw.isEmpty()) return List(24) { 0L }
        val parts = raw.split(',')
        return List(24) { idx ->
            parts.getOrNull(idx)?.toLongOrNull()?.coerceAtLeast(0L) ?: 0L
        }
    }

    fun allScreenApps(): List<Row> {
        val list = mutableListOf<Row>()
        readableDatabase.rawQuery(
            """SELECT date_key, package_name, app_name, category, duration_ms, opens
               FROM daily_app_usage
               ORDER BY date_key DESC, duration_ms DESC""",
            null
        ).use { c ->
            while (c.moveToNext()) {
                list.add(
                    mapOf(
                        "dateKey" to c.getString(0),
                        "packageName" to c.getString(1),
                        "appName" to c.getString(2),
                        "category" to c.getString(3),
                        "durationMs" to c.getLong(4),
                        "opens" to c.getInt(5)
                    )
                )
            }
        }
        return list
    }

    fun aggregatedApps(fromDateKey: String, toDateKey: String): List<Row> {
        val list = mutableListOf<Row>()
        readableDatabase.rawQuery(
            """SELECT u.package_name,
                      MAX(u.app_name) as app_name,
                      COALESCE(r.category, MAX(u.category)) as effective_cat,
                      SUM(u.duration_ms) as total_ms,
                      SUM(u.opens) as total_opens
               FROM daily_app_usage u
               LEFT JOIN app_rules r ON u.package_name = r.package_name
               WHERE u.date_key >= ? AND u.date_key <= ?
               GROUP BY u.package_name
               ORDER BY total_ms DESC""",
            arrayOf(fromDateKey, toDateKey)
        ).use { c ->
            while (c.moveToNext()) {
                list.add(
                    mapOf(
                        "packageName" to c.getString(0),
                        "appName" to c.getString(1),
                        "category" to c.getString(2),
                        "durationMs" to c.getLong(3),
                        "opens" to c.getInt(4)
                    )
                )
            }
        }
        return list
    }

    fun syncRecentScreenTime(context: Context, nowMs: Long) {
        val rules = appRules()
        val db = writableDatabase
        for (offset in -6..0) {
            val dayStart = ScreenTime.midnightOf(nowMs, offset)
            val nextStart = ScreenTime.midnightOf(nowMs, offset + 1)
            val dayEnd = minOf(nowMs, nextStart)
            val key = ScreenTime.dateKeyFor(dayStart)

            val existing = db.rawQuery(
                "SELECT total_ms, synced_at, hourly_ms FROM daily_screen_time WHERE date_key=?",
                arrayOf(key)
            ).use {
                if (it.moveToFirst()) Triple(it.getLong(0), it.getLong(1), it.getString(2).orEmpty()) else null
            }

            if (offset < 0 && existing != null && existing.second >= nextStart && existing.third.isNotEmpty()) {
                continue
            }

            val summary = ScreenTime.computeDay(context, dayStart, dayEnd, rules)
            if (offset < 0 && existing != null && existing.first > 0L && summary.totalMs == 0L) {
                continue
            }

            db.beginTransaction()
            try {
                upsertDaySummary(db, summary, nowMs)
                db.setTransactionSuccessful()
            } finally {
                db.endTransaction()
            }
        }

        val twoDaysAgo = nowMs - 2L * 86400_000L
        val missing = mutableListOf<Long>()
        readableDatabase.rawQuery(
            "SELECT id FROM sessions WHERE until_ms IS NOT NULL AND screen_ms IS NULL AND since >= ?",
            arrayOf(twoDaysAgo.toString())
        ).use { c ->
            while (c.moveToNext()) missing.add(c.getLong(0))
        }
        for (sid in missing) {
            val segs = completedSegments(db, sid)
            val usage = ScreenTime.computeSegmentsUsage(context, segs) ?: continue
            db.execSQL(
                "UPDATE sessions SET screen_ms=?, unlocks=? WHERE id=?",
                arrayOf<Any>(usage.screenMs, usage.unlocks, sid)
            )
        }
    }

    private fun completedSegments(db: SQLiteDatabase, sessionId: Long): List<Pair<Long, Long>> {
        val segs = mutableListOf<Pair<Long, Long>>()
        db.rawQuery(
            "SELECT since, until_ms FROM session_segments WHERE session_id=? AND until_ms IS NOT NULL ORDER BY since ASC",
            arrayOf(sessionId.toString())
        ).use { c ->
            while (c.moveToNext()) {
                segs.add(c.getLong(0) to c.getLong(1))
            }
        }
        return segs
    }

    private fun upsertDaySummary(db: SQLiteDatabase, summary: DayScreenSummary, syncedAt: Long) {
        val dayValues = ContentValues().apply {
            put("date_key", summary.dateKey)
            put("total_ms", summary.totalMs)
            put("productive_ms", summary.productiveMs)
            put("distraction_ms", summary.distractionMs)
            put("neutral_ms", summary.neutralMs)
            put("unlocks", summary.unlocks)
            put("longest_idle_ms", summary.longestIdleMs)
            put("hourly_ms", summary.hourlyMs.joinToString(","))
            put("synced_at", syncedAt)
        }
        db.insertWithOnConflict("daily_screen_time", null, dayValues, SQLiteDatabase.CONFLICT_REPLACE)

        db.delete("daily_app_usage", "date_key=?", arrayOf(summary.dateKey))
        for (app in summary.apps) {
            val appValues = ContentValues().apply {
                put("date_key", summary.dateKey)
                put("package_name", app.packageName)
                put("app_name", app.appName)
                put("category", app.category)
                put("duration_ms", app.durationMs)
                put("opens", app.opens)
            }
            db.insertWithOnConflict("daily_app_usage", null, appValues, SQLiteDatabase.CONFLICT_REPLACE)
        }
    }

    fun setAppCategory(packageName: String, category: String) {
        require(category == "productive" || category == "neutral" || category == "distraction") {
            "Invalid category"
        }
        val db = writableDatabase
        db.beginTransaction()
        try {
            val rule = ContentValues().apply {
                put("package_name", packageName)
                put("category", category)
            }
            db.insertWithOnConflict("app_rules", null, rule, SQLiteDatabase.CONFLICT_REPLACE)
            db.execSQL(
                "UPDATE daily_app_usage SET category=? WHERE package_name=?",
                arrayOf(category, packageName)
            )
            val affectedDates = mutableListOf<String>()
            db.rawQuery(
                "SELECT DISTINCT date_key FROM daily_app_usage WHERE package_name=?",
                arrayOf(packageName)
            ).use { c ->
                while (c.moveToNext()) affectedDates.add(c.getString(0))
            }
            for (dateKey in affectedDates) {
                recalculateDayTotals(db, dateKey)
            }
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
    }

    private fun recalculateDayTotals(db: SQLiteDatabase, dateKey: String) {
        var prod = 0L
        var dist = 0L
        var neut = 0L
        db.rawQuery(
            "SELECT category, SUM(duration_ms) FROM daily_app_usage WHERE date_key=? GROUP BY category",
            arrayOf(dateKey)
        ).use { c ->
            while (c.moveToNext()) {
                val cat = c.getString(0)
                val sum = c.getLong(1)
                when (cat) {
                    "productive" -> prod += sum
                    "distraction" -> dist += sum
                    else -> neut += sum
                }
            }
        }
        db.execSQL(
            """UPDATE daily_screen_time
               SET productive_ms=?, distraction_ms=?, neutral_ms=?, total_ms=?
               WHERE date_key=?""",
            arrayOf<Any>(prod, dist, neut, prod + dist + neut, dateKey)
        )
    }

    fun write(context: Context, method: String, args: Map<*, *>) {
        val db = writableDatabase
        val now = System.currentTimeMillis()
        val id = (args["id"] as? Number)?.toLong() ?: -1L
        var correlateSessionId: Long? = null

        db.beginTransaction()
        try {
            when (method) {
                "setSetting" -> {
                    val key = args["key"] as String
                    val value = args["value"]?.toString() ?: ""
                    when (key) {
                        "study_day_hour" -> {
                            val h = value.toIntOrNull()?.coerceIn(0, 6) ?: 0
                            putSetting(db, key, h.toString())
                        }
                        "forgotten_minutes" -> {
                            val m = value.toIntOrNull()?.coerceIn(30, 720) ?: 180
                            putSetting(db, key, m.toString())
                        }
                        "hide_widget_notes" -> {
                            putSetting(db, key, if (value == "true" || value == "1") "1" else "0")
                        }
                        "cloud_sync_screen" -> {
                            putSetting(db, key, if (value == "true" || value == "1") "1" else "0")
                        }
                        "daily_goal_minutes" -> {
                            val m = value.toIntOrNull()?.coerceIn(15, 720) ?: 120
                            putSetting(db, key, m.toString())
                        }
                        "avatar_color" -> {
                            val c = value.toLongOrNull() ?: 0xFF2C7BE5L
                            putSetting(db, key, c.toString())
                        }
                        "profile_name" -> {
                            putSetting(db, key, value.trim().take(50))
                        }
                        "profile_role" -> {
                            putSetting(db, key, value.trim().take(60))
                        }
                        "supabase_url", "supabase_key" -> {
                            putSetting(db, key, value.trim())
                        }
                        else -> error("Unknown setting")
                    }
                }
                "togglePinTopic" -> {
                    require(id > 0) { "Invalid topic." }
                    val row = db.rawQuery(
                        "SELECT pinned, archived FROM topics WHERE id=?",
                        arrayOf(id.toString())
                    ).use { if (it.moveToFirst()) Pair(it.getInt(0) != 0, it.getInt(1) != 0) else null }
                        ?: error("Topic not found.")
                    val nextPinned = !row.first
                    if (nextPinned) {
                        require(!row.second) { "Unarchive this topic before pinning it." }
                        val pinnedCount = db.rawQuery(
                            "SELECT COUNT(*) FROM topics WHERE pinned=1 AND archived=0",
                            null
                        ).use { if (it.moveToFirst()) it.getInt(0) else 0 }
                        require(pinnedCount < 3) {
                            "You can pin up to 3 topics on the home widget."
                        }
                    }
                    db.execSQL(
                        "UPDATE topics SET pinned=? WHERE id=?",
                        arrayOf<Any>(if (nextPinned) 1 else 0, id)
                    )
                }
                "pause" -> {
                    val targetId = resolveLiveSessionId(db, id)
                    if (targetId != null) {
                        val seg = db.rawQuery(
                            "SELECT id, since FROM session_segments WHERE session_id=? AND until_ms IS NULL ORDER BY id DESC LIMIT 1",
                            arrayOf(targetId.toString())
                        ).use { if (it.moveToFirst()) Pair(it.getLong(0), it.getLong(1)) else null }
                        if (seg != null) {
                            val endMs = maxOf(seg.second, now)
                            db.execSQL(
                                "UPDATE session_segments SET until_ms=? WHERE id=?",
                                arrayOf<Any>(endMs, seg.first)
                            )
                            val totalMs = sumSegmentsMs(db, targetId)
                            db.execSQL(
                                "UPDATE sessions SET paused_at=?, accumulated_ms=? WHERE id=? AND until_ms IS NULL",
                                arrayOf<Any>(endMs, totalMs, targetId)
                            )
                        }
                    }
                }
                "resume" -> {
                    val targetId = resolveLiveSessionId(db, id)
                    if (targetId != null) {
                        val isPaused = db.rawQuery(
                            "SELECT paused_at FROM sessions WHERE id=? AND until_ms IS NULL",
                            arrayOf(targetId.toString())
                        ).use { if (it.moveToFirst()) !it.isNull(0) else false }
                        if (isPaused) {
                            db.execSQL(
                                "UPDATE sessions SET paused_at=NULL WHERE id=?",
                                arrayOf<Any>(targetId)
                            )
                            val segValues = ContentValues().apply {
                                put("session_id", targetId)
                                put("since", now)
                            }
                            db.insertOrThrow("session_segments", null, segValues)
                        }
                    }
                }
                "stop" -> {
                    val targetId = resolveLiveSessionId(db, id)
                    if (targetId != null) {
                        val rowInfo = db.rawQuery(
                            "SELECT since, paused_at FROM sessions WHERE id=? AND until_ms IS NULL",
                            arrayOf(targetId.toString())
                        ).use {
                            if (it.moveToFirst()) {
                                Pair(it.getLong(0), if (it.isNull(1)) null else it.getLong(1))
                            } else null
                        }
                        if (rowInfo != null) {
                            val sinceMs = rowInfo.first
                            val pausedAt = rowInfo.second
                            val trimAt = (args["trimAt"] as? Number)?.toLong()
                            val endMs = when {
                                trimAt != null -> trimAt.coerceIn(sinceMs, now)
                                pausedAt != null -> pausedAt.coerceIn(sinceMs, now)
                                else -> maxOf(sinceMs, now)
                            }

                            if (trimAt != null) {
                                db.delete(
                                    "session_segments",
                                    "session_id=? AND since > ?",
                                    arrayOf(targetId.toString(), endMs.toString())
                                )
                                db.execSQL(
                                    "UPDATE session_segments SET until_ms=? WHERE session_id=? AND (until_ms IS NULL OR until_ms > ?)",
                                    arrayOf<Any>(endMs, targetId, endMs)
                                )
                            } else {
                                db.execSQL(
                                    "UPDATE session_segments SET until_ms=max(since, ?) WHERE session_id=? AND until_ms IS NULL",
                                    arrayOf<Any>(endMs, targetId)
                                )
                            }

                            val totalMs = sumSegmentsMs(db, targetId)
                            db.execSQL(
                                "UPDATE sessions SET until_ms=?, paused_at=NULL, accumulated_ms=? WHERE id=?",
                                arrayOf<Any>(endMs, totalMs, targetId)
                            )
                            correlateSessionId = targetId
                        }
                    }
                }
                "discard" -> {
                    val targetId = resolveLiveSessionId(db, id)
                    if (targetId != null) {
                        db.delete("session_segments", "session_id=?", arrayOf(targetId.toString()))
                        db.delete("sessions", "id=? AND until_ms IS NULL", arrayOf(targetId.toString()))
                    }
                }
                "delete" -> {
                    db.delete("session_segments", "session_id=?", arrayOf(id.toString()))
                    db.delete("sessions", "id=? AND until_ms IS NOT NULL", arrayOf(id.toString()))
                }
                "restoreSession" -> {
                    val kind = args["kind"] as String
                    require(kind == "study" || kind == "work")
                    val start = (args["start"] as Number).toLong()
                    val end = (args["end"] as Number).toLong()
                    require(start < end && end <= now) { "Cannot restore invalid interval." }
                    val overlap = hasOverlap(db, -1L, start, end, now)
                    require(!overlap) { "Another session overlaps that interval." }

                    val topicId = (args["topicId"] as? Number)?.toLong()?.let { tid ->
                        db.rawQuery("SELECT 1 FROM topics WHERE id=?", arrayOf(tid.toString()))
                            .use { if (it.moveToFirst()) tid else null }
                    }
                    val focus = (args["focus"] as? Number)?.toInt()?.takeIf { it in 1..3 }
                    val mode = (args["mode"] as? String ?: "stopwatch").let {
                        if (it == "countdown" || it == "pomodoro") it else "stopwatch"
                    }
                    val targetMs = (args["targetMs"] as? Number)?.toLong()?.takeIf { it > 0 }
                    val breakMs = (args["breakMs"] as? Number)?.toLong()?.takeIf { it > 0 }
                    val screenMs = (args["screenMs"] as? Number)?.toLong()?.takeIf { it >= 0 }
                    val unlocks = (args["unlocks"] as? Number)?.toInt()?.takeIf { it >= 0 }
                    val accMs = (args["accumulatedMs"] as? Number)?.toLong()?.coerceAtLeast(0L)
                        ?: (end - start).coerceAtLeast(0L)

                    val values = ContentValues().apply {
                        put("kind", kind)
                        put("title", (args["title"] as? String ?: "").trim())
                        put("next_step", (args["nextStep"] as? String ?: "").trim())
                        put("since", start)
                        put("until_ms", end)
                        if (topicId != null) put("topic_id", topicId) else putNull("topic_id")
                        if (focus != null) put("focus", focus) else putNull("focus")
                        if (screenMs != null) put("screen_ms", screenMs) else putNull("screen_ms")
                        if (unlocks != null) put("unlocks", unlocks) else putNull("unlocks")
                        put("mode", mode)
                        if (targetMs != null) put("target_ms", targetMs) else putNull("target_ms")
                        if (breakMs != null) put("break_ms", breakMs) else putNull("break_ms")
                        put("is_break", if (args["isBreak"] == true) 1 else 0)
                        put("is_manual", if (args["isManual"] == true) 1 else 0)
                        putNull("paused_at")
                        put("accumulated_ms", accMs)
                    }
                    val newId = db.insertOrThrow("sessions", null, values)
                    @Suppress("UNCHECKED_CAST")
                    val segs = args["segments"] as? List<Map<*, *>>
                    if (!segs.isNullOrEmpty()) {
                        for (seg in segs) {
                            val sStart = (seg["start"] as Number).toLong()
                            val sEnd = (seg["end"] as? Number)?.toLong() ?: end
                            db.insertOrThrow("session_segments", null, ContentValues().apply {
                                put("session_id", newId)
                                put("since", sStart)
                                put("until_ms", maxOf(sStart, sEnd))
                            })
                        }
                    } else {
                        db.insertOrThrow("session_segments", null, ContentValues().apply {
                            put("session_id", newId)
                            put("since", start)
                            put("until_ms", end)
                        })
                    }
                }
                "updateMeta" -> {
                    require(id > 0) { "Invalid session." }
                    val values = ContentValues()
                    if (args.containsKey("title")) {
                        values.put("title", (args["title"] as? String ?: "").trim())
                    }
                    if (args.containsKey("nextStep")) {
                        values.put("next_step", (args["nextStep"] as? String ?: "").trim().take(80))
                    }
                    if (args.containsKey("focus")) {
                        val focus = (args["focus"] as? Number)?.toInt()
                        if (focus == null) {
                            values.putNull("focus")
                        } else {
                            require(focus in 1..3) { "Invalid focus rating." }
                            values.put("focus", focus)
                        }
                    }
                    if (args.containsKey("topicId")) {
                        val topicId = (args["topicId"] as? Number)?.toLong()
                        if (topicId == null) values.putNull("topic_id") else values.put("topic_id", topicId)
                    }
                    if (values.size() > 0) {
                        check(db.update("sessions", values, "id=?", arrayOf(id.toString())) == 1)
                    }
                }
                "start", "save" -> {
                    val kind = args["kind"] as String
                    require(kind == "study" || kind == "work")
                    val live = method == "start"
                    val start = if (live) now else (args["start"] as Number).toLong()
                    val end = if (live) Long.MAX_VALUE else (args["end"] as Number).toLong()
                    require(start < end && (live || end <= now)) {
                        "Choose a start before the end, both in the past."
                    }
                    if (live) {
                        val liveExists = db.rawQuery(
                            "SELECT 1 FROM sessions WHERE until_ms IS NULL LIMIT 1",
                            null
                        ).use { it.moveToFirst() }
                        require(!liveExists) { "Finish or discard your active session first." }
                    }
                    val overlap = hasOverlap(db, id, start, end, now)
                    require(!overlap) { "That time overlaps another session. Check your history." }

                    val topicId = (args["topicId"] as? Number)?.toLong()
                    val validTopicId = if (topicId != null && topicId > 0) {
                        db.rawQuery("SELECT 1 FROM topics WHERE id=?", arrayOf(topicId.toString()))
                            .use { if (it.moveToFirst()) topicId else null }
                    } else null

                    val focus = (args["focus"] as? Number)?.toInt()
                    if (focus != null) require(focus in 1..3) { "Invalid focus rating." }

                    val mode = (args["mode"] as? String ?: "stopwatch").let {
                        if (it == "countdown" || it == "pomodoro") it else "stopwatch"
                    }
                    val targetMs = (args["targetMs"] as? Number)?.toLong()?.takeIf { it > 0 }
                    val breakMs = (args["breakMs"] as? Number)?.toLong()?.takeIf { it > 0 }
                    val isBreak = if (args["isBreak"] == true) 1 else 0
                    val isManual = if (!live && args["isManual"] == true) 1 else 0
                    val nextStep = (args["nextStep"] as? String ?: "").trim().take(80)

                    val values = ContentValues().apply {
                        put("kind", kind)
                        put("title", (args["title"] as? String ?: "").trim())
                        put("next_step", nextStep)
                        put("since", start)
                        if (!live) put("until_ms", end)
                        if (validTopicId != null) put("topic_id", validTopicId) else putNull("topic_id")
                        if (focus != null) put("focus", focus) else putNull("focus")
                        put("mode", mode)
                        if (targetMs != null) put("target_ms", targetMs) else putNull("target_ms")
                        if (breakMs != null) put("break_ms", breakMs) else putNull("break_ms")
                        put("is_break", isBreak)
                        put("is_manual", isManual)
                        putNull("paused_at")
                        put("accumulated_ms", if (live) 0L else (end - start).coerceAtLeast(0L))
                    }

                    if (id < 0) {
                        val newId = db.insertOrThrow("sessions", null, values)
                        val segValues = ContentValues().apply {
                            put("session_id", newId)
                            put("since", start)
                            if (!live) put("until_ms", end)
                        }
                        db.insertOrThrow("session_segments", null, segValues)
                        if (!live && now - start <= 7L * 86400_000L) {
                            correlateSessionId = newId
                        }
                    } else {
                        check(
                            db.update(
                                "sessions",
                                values,
                                "id=? AND until_ms IS NOT NULL",
                                arrayOf(id.toString())
                            ) == 1
                        )
                        db.delete("session_segments", "session_id=?", arrayOf(id.toString()))
                        val segValues = ContentValues().apply {
                            put("session_id", id)
                            put("since", start)
                            put("until_ms", end)
                        }
                        db.insertOrThrow("session_segments", null, segValues)
                        if (now - start <= 7L * 86400_000L) {
                            correlateSessionId = id
                        }
                    }
                }
                "saveTopic" -> {
                    val name = (args["name"] as? String ?: "").trim()
                    require(name.isNotEmpty() && name.length <= 40) {
                        "Enter a topic name (up to 40 characters)."
                    }
                    val kind = args["kind"] as String
                    require(kind == "study" || kind == "work")
                    val color = (args["color"] as Number).toLong()
                    val goalMinutes = ((args["goalMinutes"] as? Number)?.toInt() ?: 0).coerceAtLeast(0)
                    val archived = if (args["archived"] == true) 1 else 0
                    val duplicate = db.rawQuery(
                        "SELECT 1 FROM topics WHERE id != ? AND lower(name) = lower(?) AND kind = ? LIMIT 1",
                        arrayOf(id.toString(), name, kind)
                    ).use { it.moveToFirst() }
                    require(!duplicate) { "A $kind topic named \"$name\" already exists." }

                    val values = ContentValues().apply {
                        put("name", name)
                        put("kind", kind)
                        put("color", color)
                        put("goal_minutes", goalMinutes)
                        put("archived", archived)
                        if (archived == 1) put("pinned", 0)
                    }
                    if (id < 0) {
                        values.put("pinned", 0)
                        values.put("created_at", now)
                        db.insertOrThrow("topics", null, values)
                    } else {
                        check(db.update("topics", values, "id=?", arrayOf(id.toString())) == 1)
                    }
                }
                "deleteTopic" -> {
                    require(id > 0) { "Invalid topic." }
                    db.execSQL("UPDATE sessions SET topic_id = NULL WHERE topic_id = ?", arrayOf<Any>(id))
                    db.delete("topics", "id=?", arrayOf(id.toString()))
                }
                else -> error("Unknown action")
            }
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }

        val sid = correlateSessionId
        if (sid != null && sid > 0) {
            val segs = completedSegments(writableDatabase, sid)
            val corr = ScreenTime.computeSegmentsUsage(context, segs)
            if (corr != null) {
                writableDatabase.execSQL(
                    "UPDATE sessions SET screen_ms=?, unlocks=? WHERE id=?",
                    arrayOf<Any>(corr.screenMs, corr.unlocks, sid)
                )
            }
        }
    }

    private fun putSetting(db: SQLiteDatabase, key: String, value: String) {
        val cv = ContentValues().apply {
            put("key", key)
            put("value", value)
        }
        db.insertWithOnConflict("kv_settings", null, cv, SQLiteDatabase.CONFLICT_REPLACE)
    }

    private fun resolveLiveSessionId(db: SQLiteDatabase, requestedId: Long): Long? {
        if (requestedId > 0) {
            val exists = db.rawQuery(
                "SELECT id FROM sessions WHERE id=? AND until_ms IS NULL",
                arrayOf(requestedId.toString())
            ).use { if (it.moveToFirst()) it.getLong(0) else null }
            if (exists != null) return exists
        }
        return db.rawQuery(
            "SELECT id FROM sessions WHERE until_ms IS NULL ORDER BY since DESC LIMIT 1",
            null
        ).use { if (it.moveToFirst()) it.getLong(0) else null }
    }

    private fun hasOverlap(
        db: SQLiteDatabase,
        ignoreSessionId: Long,
        start: Long,
        end: Long,
        now: Long
    ): Boolean = db.rawQuery(
        """SELECT 1 FROM sessions s
           WHERE s.id != ?
             AND (
               (EXISTS (SELECT 1 FROM session_segments seg WHERE seg.session_id = s.id)
                 AND EXISTS (
                   SELECT 1 FROM session_segments seg
                   WHERE seg.session_id = s.id
                     AND seg.since < ?
                     AND (
                       (seg.until_ms IS NOT NULL AND seg.until_ms > ?)
                       OR (seg.until_ms IS NULL AND s.paused_at IS NULL AND ? > ?)
                     )
                 ))
               OR
               (NOT EXISTS (SELECT 1 FROM session_segments seg WHERE seg.session_id = s.id)
                 AND s.since < ?
                 AND COALESCE(s.until_ms, s.paused_at, ?) > ?)
             )
           LIMIT 1""",
        arrayOf(
            ignoreSessionId.toString(),
            end.toString(),
            start.toString(),
            now.toString(),
            start.toString(),
            end.toString(),
            now.toString(),
            start.toString()
        )
    ).use { it.moveToFirst() }

    private fun sumSegmentsMs(db: SQLiteDatabase, sessionId: Long): Long =
        db.rawQuery(
            "SELECT COALESCE(SUM(MAX(0, until_ms - since)), 0) FROM session_segments WHERE session_id=? AND until_ms IS NOT NULL",
            arrayOf(sessionId.toString())
        ).use { if (it.moveToFirst()) it.getLong(0) else 0L }

    fun previewImport(raw: String): Map<String, Int> {
        val root = JSONObject(raw)
        val topicsArr = root.optJSONArray("topics") ?: JSONArray()
        val sessionsArr = root.optJSONArray("sessions") ?: JSONArray()
        val daysArr = root.optJSONArray("screenDays") ?: JSONArray()
        val db = readableDatabase
        val now = System.currentTimeMillis()

        var newTopics = 0
        for (i in 0 until topicsArr.length()) {
            val obj = topicsArr.getJSONObject(i)
            val name = obj.optString("name", "").trim()
            val kind = obj.optString("kind", "study")
            if (name.isEmpty() || (kind != "study" && kind != "work")) continue
            val exists = db.rawQuery(
                "SELECT 1 FROM topics WHERE lower(name)=lower(?) AND kind=? LIMIT 1",
                arrayOf(name, kind)
            ).use { it.moveToFirst() }
            if (!exists) newTopics++
        }

        val hasLive = db.rawQuery("SELECT 1 FROM sessions WHERE until_ms IS NULL LIMIT 1", null)
            .use { it.moveToFirst() }
        var liveSeen = hasLive
        var newSessions = 0
        var skippedSessions = 0
        for (i in 0 until sessionsArr.length()) {
            val obj = sessionsArr.getJSONObject(i)
            val kind = obj.optString("kind", "")
            if (kind != "study" && kind != "work") {
                skippedSessions++
                continue
            }
            val start = obj.optLong("start", -1L)
            val isEndNull = obj.isNull("end")
            val end = if (isEndNull) Long.MAX_VALUE else obj.optLong("end", -1L)
            if (start <= 0 || (!isEndNull && (end <= start || end > now)) || (isEndNull && liveSeen)) {
                skippedSessions++
                continue
            }
            val overlap = db.rawQuery(
                "SELECT 1 FROM sessions WHERE since < ? AND (until_ms IS NULL OR until_ms > ?) LIMIT 1",
                arrayOf(end.toString(), start.toString())
            ).use { it.moveToFirst() }
            if (overlap) {
                skippedSessions++
            } else {
                if (isEndNull) liveSeen = true
                newSessions++
            }
        }

        return mapOf(
            "topicsCount" to topicsArr.length(),
            "newTopicsCount" to newTopics,
            "sessionsCount" to sessionsArr.length(),
            "newSessionsCount" to newSessions,
            "skippedSessionsCount" to skippedSessions,
            "screenDaysCount" to daysArr.length()
        )
    }

    fun importJson(raw: String): Triple<Int, Int, Int> {
        val root = JSONObject(raw)
        val topicsArr = root.optJSONArray("topics") ?: JSONArray()
        val sessionsArr = root.optJSONArray("sessions") ?: JSONArray()
        val daysArr = root.optJSONArray("screenDays") ?: JSONArray()
        val appsArr = root.optJSONArray("screenApps") ?: JSONArray()
        val rulesObj = root.optJSONObject("appRules")
        val settingsObj = root.optJSONObject("settings")
        val now = System.currentTimeMillis()
        var importedTopics = 0
        var importedSessions = 0
        var skippedSessions = 0

        val db = writableDatabase
        db.beginTransaction()
        try {
            val topicIdMap = mutableMapOf<Long, Long>()
            for (i in 0 until topicsArr.length()) {
                val obj = topicsArr.getJSONObject(i)
                val oldId = obj.optLong("id", -1L)
                val name = obj.optString("name", "").trim()
                val kind = obj.optString("kind", "study")
                if (name.isEmpty() || (kind != "study" && kind != "work")) continue
                val existingId = db.rawQuery(
                    "SELECT id FROM topics WHERE lower(name)=lower(?) AND kind=? LIMIT 1",
                    arrayOf(name, kind)
                ).use { if (it.moveToFirst()) it.getLong(0) else null }

                val newId = if (existingId != null) {
                    existingId
                } else {
                    val values = ContentValues().apply {
                        put("name", name.take(40))
                        put("kind", kind)
                        put("color", obj.optLong("color", 0xFF2C7BE5))
                        put("goal_minutes", obj.optInt("goalMinutes", 0).coerceAtLeast(0))
                        put("archived", if (obj.optBoolean("archived", false)) 1 else 0)
                        put("pinned", 0)
                        put("created_at", obj.optLong("createdAt", now))
                    }
                    importedTopics++
                    db.insertOrThrow("topics", null, values)
                }
                if (oldId > 0) topicIdMap[oldId] = newId
            }

            val hasLive = db.rawQuery("SELECT 1 FROM sessions WHERE until_ms IS NULL LIMIT 1", null)
                .use { it.moveToFirst() }
            var liveInserted = hasLive

            for (i in 0 until sessionsArr.length()) {
                val obj = sessionsArr.getJSONObject(i)
                val kind = obj.optString("kind", "")
                if (kind != "study" && kind != "work") {
                    skippedSessions++
                    continue
                }
                val start = obj.optLong("start", -1L)
                val isEndNull = obj.isNull("end")
                val end = if (isEndNull) Long.MAX_VALUE else obj.optLong("end", -1L)
                if (start <= 0 || (!isEndNull && (end <= start || end > now))) {
                    skippedSessions++
                    continue
                }
                if (isEndNull && liveInserted) {
                    skippedSessions++
                    continue
                }
                val overlap = db.rawQuery(
                    "SELECT 1 FROM sessions WHERE since < ? AND (until_ms IS NULL OR until_ms > ?) LIMIT 1",
                    arrayOf(end.toString(), start.toString())
                ).use { it.moveToFirst() }
                if (overlap) {
                    skippedSessions++
                    continue
                }

                val oldTopicId = if (obj.isNull("topicId")) null else obj.optLong("topicId", -1L)
                val mappedTopicId = if (oldTopicId != null) topicIdMap[oldTopicId] else null
                val focus = if (obj.isNull("focus")) null else obj.optInt("focus", -1).takeIf { it in 1..3 }
                val screenMs = if (obj.isNull("screenMs")) null else obj.optLong("screenMs", -1L).takeIf { it >= 0 }
                val unlocks = if (obj.isNull("unlocks")) null else obj.optInt("unlocks", -1).takeIf { it >= 0 }
                val mode = obj.optString("mode", "stopwatch").let {
                    if (it == "countdown" || it == "pomodoro") it else "stopwatch"
                }
                val targetMs = if (obj.isNull("targetMs")) null else obj.optLong("targetMs", -1L).takeIf { it > 0 }
                val breakMs = if (obj.isNull("breakMs")) null else obj.optLong("breakMs", -1L).takeIf { it > 0 }
                val isBreak = if (obj.optBoolean("isBreak", false)) 1 else 0
                val isManual = if (obj.optBoolean("isManual", false)) 1 else 0
                val pausedAt = if (obj.isNull("pausedAt")) null else obj.optLong("pausedAt", -1L).takeIf { it > 0 }
                val accDefault = if (!isEndNull) (end - start).coerceAtLeast(0L) else 0L
                val accumulatedMs = obj.optLong("accumulatedMs", accDefault).coerceAtLeast(0L)

                val values = ContentValues().apply {
                    put("kind", kind)
                    put("title", obj.optString("title", "").trim().take(120))
                    put("next_step", obj.optString("nextStep", "").trim().take(80))
                    put("since", start)
                    if (!isEndNull) put("until_ms", end)
                    if (mappedTopicId != null) put("topic_id", mappedTopicId)
                    if (focus != null) put("focus", focus)
                    if (screenMs != null) put("screen_ms", screenMs)
                    if (unlocks != null) put("unlocks", unlocks)
                    put("mode", mode)
                    if (targetMs != null) put("target_ms", targetMs)
                    if (breakMs != null) put("break_ms", breakMs)
                    put("is_break", isBreak)
                    put("is_manual", isManual)
                    if (pausedAt != null && isEndNull) put("paused_at", pausedAt)
                    put("accumulated_ms", accumulatedMs)
                }
                val newSessionId = db.insertOrThrow("sessions", null, values)

                val segsArr = obj.optJSONArray("segments")
                if (segsArr != null && segsArr.length() > 0) {
                    for (j in 0 until segsArr.length()) {
                        val segObj = segsArr.getJSONObject(j)
                        val sStart = segObj.optLong("start", -1L)
                        val sEndNull = segObj.isNull("end")
                        val sEnd = if (sEndNull) null else segObj.optLong("end", -1L)
                        if (sStart <= 0) continue
                        val sv = ContentValues().apply {
                            put("session_id", newSessionId)
                            put("since", sStart)
                            if (sEnd != null && sEnd >= sStart) put("until_ms", sEnd)
                        }
                        db.insertOrThrow("session_segments", null, sv)
                    }
                } else {
                    val sv = ContentValues().apply {
                        put("session_id", newSessionId)
                        put("since", start)
                        if (!isEndNull) put("until_ms", end)
                    }
                    db.insertOrThrow("session_segments", null, sv)
                }

                if (isEndNull) liveInserted = true
                importedSessions++
            }

            if (rulesObj != null) {
                val keys = rulesObj.keys()
                while (keys.hasNext()) {
                    val pkg = keys.next()
                    val cat = rulesObj.optString(pkg, "")
                    if (cat == "productive" || cat == "neutral" || cat == "distraction") {
                        val rv = ContentValues().apply {
                            put("package_name", pkg)
                            put("category", cat)
                        }
                        db.insertWithOnConflict("app_rules", null, rv, SQLiteDatabase.CONFLICT_IGNORE)
                    }
                }
            }

            if (settingsObj != null) {
                val keys = settingsObj.keys()
                while (keys.hasNext()) {
                    val k = keys.next()
                    if (k == "study_day_hour" || k == "forgotten_minutes" || k == "hide_widget_notes") {
                        putSetting(db, k, settingsObj.optString(k, ""))
                    }
                }
            }

            for (i in 0 until daysArr.length()) {
                val obj = daysArr.getJSONObject(i)
                val dateKey = obj.optString("dateKey", "")
                if (dateKey.isEmpty()) continue
                val dv = ContentValues().apply {
                    put("date_key", dateKey)
                    put("total_ms", obj.optLong("totalMs", 0L))
                    put("productive_ms", obj.optLong("productiveMs", 0L))
                    put("distraction_ms", obj.optLong("distractionMs", 0L))
                    put("neutral_ms", obj.optLong("neutralMs", 0L))
                    put("unlocks", obj.optInt("unlocks", 0))
                    put("longest_idle_ms", obj.optLong("longestIdleMs", 0L))
                    val hArr = obj.optJSONArray("hourlyMs")
                    if (hArr != null && hArr.length() == 24) {
                        val parts = (0 until 24).map { idx -> hArr.optLong(idx, 0L).coerceAtLeast(0L) }
                        put("hourly_ms", parts.joinToString(","))
                    }
                    put("synced_at", obj.optLong("syncedAt", now))
                }
                db.insertWithOnConflict("daily_screen_time", null, dv, SQLiteDatabase.CONFLICT_IGNORE)
            }

            for (i in 0 until appsArr.length()) {
                val obj = appsArr.getJSONObject(i)
                val dateKey = obj.optString("dateKey", "")
                val pkg = obj.optString("packageName", "")
                if (dateKey.isEmpty() || pkg.isEmpty()) continue
                val av = ContentValues().apply {
                    put("date_key", dateKey)
                    put("package_name", pkg)
                    put("app_name", obj.optString("appName", pkg))
                    put("category", obj.optString("category", "neutral"))
                    put("duration_ms", obj.optLong("durationMs", 0L))
                    put("opens", obj.optInt("opens", 0))
                }
                db.insertWithOnConflict("daily_app_usage", null, av, SQLiteDatabase.CONFLICT_IGNORE)
            }

            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
        return Triple(importedTopics, importedSessions, skippedSessions)
    }
}
