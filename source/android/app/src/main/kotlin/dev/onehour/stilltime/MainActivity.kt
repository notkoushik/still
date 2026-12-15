package dev.onehour.stilltime

import android.content.Context
import android.content.ContentValues
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

// The activity and widget run in the same Android process. Serialize all writes,
// including double taps, and refresh every widget instance after each change.
internal object Logbook {
    val executor = Executors.newSingleThreadExecutor()
    private val ui = Handler(Looper.getMainLooper())
    var onChange: (() -> Unit)? = null
    private var store: Store? = null

    fun change(context: Context, method: String, args: Map<*, *>,
               result: MethodChannel.Result? = null, finish: (() -> Unit)? = null) {
        val app = context.applicationContext
        executor.execute {
            try {
                val db = store ?: Store(app).also { store = it }
                if (method != "read") db.write(method, args)
                val rows = db.rows()
                runCatching { StillWidget.render(app, rows) }.onFailure {
                    android.util.Log.e("Still", "Widget refresh failed", it)
                }
                ui.post {
                    result?.success(rows)
                    if (result == null && method != "read") onChange?.invoke()
                }
            } catch (e: Exception) {
                ui.post { result?.error("storage", e.message, null) }
                if (result == null) {
                    android.util.Log.e("Still", "Widget action failed", e)
                    runCatching { store?.let { StillWidget.render(app, it.rows()) } }
                    ui.post { android.widget.Toast.makeText(app, "Open Still to check your timer.", android.widget.Toast.LENGTH_SHORT).show() }
                }
            } finally {
                finish?.invoke()
            }
        }
    }
}

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "still/log")
        channel.setMethodCallHandler { call, result ->
            Logbook.change(this, call.method, call.arguments as? Map<*, *> ?: emptyMap<String, Any>(), result)
        }
        Logbook.onChange = { channel.invokeMethod("changed", null) }
    }
    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        Logbook.onChange = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}

internal typealias Row = Map<String, Any?>

private class Store(ctx: Context) : SQLiteOpenHelper(ctx, "still.db", null, 1) {
    override fun onCreate(db: SQLiteDatabase) {
        db.execSQL("""CREATE TABLE sessions (
            id INTEGER PRIMARY KEY AUTOINCREMENT, kind TEXT NOT NULL,
            title TEXT NOT NULL, since INTEGER NOT NULL, until_ms INTEGER,
            CHECK(until_ms IS NULL OR until_ms >= since))""")
    }
    override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) = Unit

    fun rows(): List<Row> {
        val rows = mutableListOf<Row>()
        readableDatabase.rawQuery("SELECT id,kind,title,since,until_ms FROM sessions ORDER BY since DESC,id DESC", null).use { c ->
            while (c.moveToNext()) {
                rows.add(mapOf("id" to c.getLong(0), "kind" to c.getString(1),
                    "title" to c.getString(2), "start" to c.getLong(3),
                    "end" to if (c.isNull(4)) null else c.getLong(4)))
            }
        }
        return rows
    }
    fun write(method: String, args: Map<*, *>) {
        val db = writableDatabase
        val now = System.currentTimeMillis()
        val id = (args["id"] as? Number)?.toLong() ?: -1L
        db.beginTransaction()
        try {
            when (method) {
                "stop" -> db.execSQL("UPDATE sessions SET until_ms=max(since,?) WHERE id=? AND until_ms IS NULL", arrayOf(now, id))
                "delete" -> db.delete("sessions", "id=? AND until_ms IS NOT NULL", arrayOf(id.toString()))
                "start", "save" -> {
                    val kind = args["kind"] as String
                    require(kind == "study" || kind == "work")
                    val live = method == "start"
                    val start = if (live) now else (args["start"] as Number).toLong()
                    val end = if (live) Long.MAX_VALUE else (args["end"] as Number).toLong()
                    require(start < end && (live || end <= now)) { "Choose a start before the end, both in the past." }
                    val overlap = db.rawQuery("""SELECT 1 FROM sessions WHERE id != ?
                        AND since < ? AND (until_ms IS NULL OR until_ms > ?) LIMIT 1""",
                        arrayOf(id.toString(), end.toString(), start.toString())).use { it.moveToFirst() }
                    require(!overlap) { "That time overlaps another session. Check your history." }
                    val values = ContentValues().apply {
                        put("kind", kind)
                        put("title", (args["title"] as? String ?: "").trim())
                        put("since", start)
                        if (!live) put("until_ms", end)
                    }
                    if (id < 0) db.insertOrThrow("sessions", null, values)
                    else check(db.update("sessions", values, "id=? AND until_ms IS NOT NULL", arrayOf(id.toString())) == 1)
                }
                else -> error("Unknown action")
            }
            db.setTransactionSuccessful()
        } finally { db.endTransaction() }
    }
}
