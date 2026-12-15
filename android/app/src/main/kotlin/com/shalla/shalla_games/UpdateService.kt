package com.shalla.shalla_games

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat
import java.io.File
import java.net.HttpURLConnection
import java.net.URL

/**
 * Downloads the update APK as a foreground service, so it keeps running while
 * the app is in the background or the screen is off, and the phone shows a
 * progress notification the whole time.
 *
 * Progress is written to shared preferences as well as the notification, so the
 * screen can show it again when the app comes back.
 */
class UpdateService : Service() {

    companion object {
        const val CHANNEL_ID = "shalla_download"
        const val NOTIF_ID = 1002
        const val PREFS = "shalla_dl"

        @Volatile
        var running = false
            private set

        fun prefs(c: Context): SharedPreferences = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

        fun stateOf(c: Context): Map<String, Any?> {
            val p = prefs(c)
            return mapOf(
                "running" to (running || p.getBoolean("running", false)),
                "received" to p.getLong("received", 0L),
                "total" to p.getLong("total", 0L),
                "done" to p.getBoolean("done", false),
                "error" to p.getString("error", null),
                "bps" to p.getFloat("bps", 0f),
                "path" to p.getString("path", null)
            )
        }
    }

    private var worker: Thread? = null
    private var cancelled = false

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val ch = NotificationChannel(CHANNEL_ID, "تحديث التطبيق", NotificationManager.IMPORTANCE_LOW)
            ch.description = "بينزّل نسخة جديدة من الشلة جيمز"
            ch.setShowBadge(false)
            nm.createNotificationChannel(ch)
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val url = intent?.getStringExtra("url")
        val path = intent?.getStringExtra("path")
        if (url.isNullOrBlank() || path.isNullOrBlank()) {
            stopSelf()
            return START_NOT_STICKY
        }
        // Android wants the notification up almost immediately after start.
        startForeground(NOTIF_ID, buildNotification(0, 0, "بنجهّز التحميل…", false))
        if (running) return START_NOT_STICKY
        cancelled = false
        running = true
        prefs(this).edit()
            .putBoolean("running", true)
            .putBoolean("done", false)
            .putLong("received", 0L)
            .putLong("total", 0L)
            .putString("error", null)
            .putFloat("bps", 0f)
            .putString("path", path)
            .apply()
        worker = Thread { download(url, path) }.also { it.start() }
        return START_NOT_STICKY
    }

    private fun download(url: String, path: String) {
        val target = File(path)
        target.parentFile?.mkdirs()
        val part = File("$path.part")
        var conn: HttpURLConnection? = null
        try {
            val c = (URL(url).openConnection() as HttpURLConnection).apply {
                instanceFollowRedirects = true
                connectTimeout = 20000
                readTimeout = 20000
                setRequestProperty("User-Agent", "shalla-games")
            }
            conn = c
            val code = c.responseCode
            if (code !in 200..299) throw IllegalStateException("HTTP $code")
            val total = c.contentLengthLong.coerceAtLeast(0L)
            var received = 0L
            val started = System.currentTimeMillis()
            val buffer = ByteArray(64 * 1024)
            var lastNotify = 0L
            part.outputStream().use { out ->
                c.inputStream.use { input ->
                    while (true) {
                        if (cancelled) throw IllegalStateException("اتلغى")
                        val n = input.read(buffer)
                        if (n <= 0) break
                        out.write(buffer, 0, n)
                        received += n
                        val now = System.currentTimeMillis()
                        if (now - lastNotify > 400) {
                            lastNotify = now
                            val secs = (now - started) / 1000.0
                            val bps = if (secs > 0) (received / secs).toFloat() else 0f
                            publish(received, total, bps, false)
                        }
                    }
                }
            }
            if (target.exists()) target.delete()
            if (!part.renameTo(target)) {
                part.copyTo(target, overwrite = true)
                part.delete()
            }
            val secs = (System.currentTimeMillis() - started) / 1000.0
            publish(received, total, if (secs > 0) (received / secs).toFloat() else 0f, true)
        } catch (e: Throwable) {
            part.delete()
            prefs(this).edit()
                .putBoolean("running", false)
                .putBoolean("done", false)
                .putString("error", e.message ?: "فشل التحميل")
                .apply()
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.notify(NOTIF_ID, buildNotification(0, 0, "التحميل وقف: ${e.message ?: ""}", false))
        } finally {
            running = false
            conn?.disconnect()
            stopForeground(STOP_FOREGROUND_DETACH)
            stopSelf()
        }
    }

    private fun publish(received: Long, total: Long, bps: Float, done: Boolean) {
        prefs(this).edit()
            .putLong("received", received)
            .putLong("total", total)
            .putBoolean("done", done)
            .putBoolean("running", !done)
            .putFloat("bps", bps)
            .apply()
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val pct = if (total > 0) ((received * 100) / total).toInt() else 0
        val mb = { b: Long -> String.format("%.1f", b / 1048576.0) }
        val text = if (done) "خلص — افتح اللعبة ودوس تثبيت"
        else if (total > 0) "$pct% · ${mb(received)} من ${mb(total)} ميجا"
        else "${mb(received)} ميجا"
        nm.notify(NOTIF_ID, buildNotification(pct, total, text, done))
    }

    private fun buildNotification(pct: Int, total: Long, text: String, done: Boolean): Notification {
        val open = PendingIntent.getActivity(
            this, 0, Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val b = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.stat_sys_download)
            .setContentTitle(if (done) "التحديث نزل" else "بننزّل التحديث")
            .setContentText(text)
            .setOngoing(!done)
            .setOnlyAlertOnce(true)
            .setContentIntent(open)
            .setPriority(NotificationCompat.PRIORITY_LOW)
        if (total > 0 && !done) {
            b.setProgress(100, pct, false)
            b.setSmallIcon(android.R.drawable.stat_sys_download)
        }
        if (done) b.setSmallIcon(android.R.drawable.stat_sys_download_done)
        return b.build()
    }

    override fun onDestroy() {
        cancelled = true
        running = false
        prefs(this).edit().putBoolean("running", false).apply()
        super.onDestroy()
    }
}
