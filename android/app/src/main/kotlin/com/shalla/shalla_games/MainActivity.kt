package com.shalla.shalla_games

import android.app.NotificationChannel
import android.app.NotificationManager
import android.bluetooth.BluetoothAdapter
import android.content.Context
import android.content.Intent
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.content.FileProvider
import java.io.File
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** The two things no package gives us: renaming the adapter so our room is
 *  readable in other phones' lists, and reading the system location toggle
 *  (discovery silently returns nothing while it is off). */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "shalla/bt")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getName" -> result.success(BluetoothAdapter.getDefaultAdapter()?.name)
                    "setName" -> {
                        try {
                            val n = call.argument<String>("name")
                            result.success(BluetoothAdapter.getDefaultAdapter()?.setName(n) ?: false)
                        } catch (e: Throwable) {
                            result.error("setName", e.message, null)
                        }
                    }
                    "locationEnabled" -> {
                        val lm = getSystemService(Context.LOCATION_SERVICE) as? LocationManager
                        val on = try {
                            lm?.isProviderEnabled(LocationManager.GPS_PROVIDER) == true ||
                                lm?.isProviderEnabled(LocationManager.NETWORK_PROVIDER) == true
                        } catch (e: Throwable) { false }
                        result.success(on)
                    }
                    "nativeLibDir" -> result.success(applicationInfo.nativeLibraryDir)
                    "supportedAbis" -> result.success(Build.SUPPORTED_64_BIT_ABIS.toList())
                    // The ABI this app is actually running as: the update must
                    // match it, not what the chip could theoretically do.
                    "is64Bit" -> result.success(if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) android.os.Process.is64Bit() else false)
                    "requestNotifications" -> {
                        try {
                            if (Build.VERSION.SDK_INT >= 33 &&
                                checkSelfPermission("android.permission.POST_NOTIFICATIONS") != android.content.pm.PackageManager.PERMISSION_GRANTED
                            ) {
                                requestPermissions(arrayOf("android.permission.POST_NOTIFICATIONS"), 42)
                            }
                            result.success(true)
                        } catch (e: Throwable) { result.error("notif", e.message, null) }
                    }
                    "startDownload" -> {
                        try {
                            val url = call.argument<String>("url") ?: ""
                            val path = call.argument<String>("path") ?: ""
                            if (url.isEmpty() || path.isEmpty()) {
                                result.error("download", "missing url or path", null)
                            } else {
                                val i = Intent(this, UpdateService::class.java).apply {
                                    putExtra("url", url)
                                    putExtra("path", path)
                                }
                                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                    startForegroundService(i)
                                } else {
                                    startService(i)
                                }
                                result.success(true)
                            }
                        } catch (e: Throwable) { result.error("download", e.message, null) }
                    }
                    "downloadState" -> result.success(UpdateService.stateOf(this))
                    // Free space on the data partition: the APK has to fit and
                    // still leave room for the installer to unpack it.
                    "freeBytes" -> {
                        try { result.success(filesDir.usableSpace) }
                        catch (e: Throwable) { result.success(null) }
                    }
                    "openUrl" -> {
                        try {
                            val u = call.argument<String>("url") ?: ""
                            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(u)))
                            result.success(true)
                        } catch (e: Throwable) { result.error("url", e.message, null) }
                    }
                    "cancelDownload" -> {
                        try {
                            stopService(Intent(this, UpdateService::class.java))
                            result.success(true)
                        } catch (e: Throwable) { result.error("cancel", e.message, null) }
                    }
                    "canInstall" -> {
                        val ok = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
                            packageManager.canRequestPackageInstalls() else true
                        result.success(ok)
                    }
                    "installSettings" -> {
                        try {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                startActivity(Intent(android.provider.Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                    Uri.parse("package:$packageName")))
                            }
                            result.success(true)
                        } catch (e: Throwable) { result.error("settings", e.message, null) }
                    }
                    "installApk" -> {
                        try {
                            val path = call.argument<String>("path") ?: ""
                            val f = File(path)
                            if (!f.exists() || f.length() < 1000000L) {
                                result.error("install", "file missing or incomplete", null)
                            } else {
                                val uri = FileProvider.getUriForFile(this, "$packageName.files", f)
                                val i = Intent(Intent.ACTION_VIEW).apply {
                                    setDataAndType(uri, "application/vnd.android.package-archive")
                                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                startActivity(i)
                                result.success(true)
                            }
                        } catch (e: Throwable) { result.error("install", e.message, null) }
                    }
                    "copyAsset" -> {
                        try {
                            val src = call.argument<String>("asset") ?: ""
                            val dst = call.argument<String>("path") ?: ""
                            val out = File(dst)
                            out.parentFile?.mkdirs()
                            assets.open(src).use { input ->
                                out.outputStream().use { output ->
                                    input.copyTo(output, 1 shl 20)
                                }
                            }
                            result.success(out.length())
                        } catch (e: Throwable) { result.error("copyAsset", e.message, null) }
                    }
                    "notify" -> {
                        try {
                            val title = call.argument<String>("title") ?: "الشلة جيمز"
                            val body = call.argument<String>("body") ?: ""
                            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                            val id = "shalla_updates"
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                nm.createNotificationChannel(NotificationChannel(id, "تحديثات", NotificationManager.IMPORTANCE_DEFAULT))
                            }
                            val n = NotificationCompat.Builder(this, id)
                                .setSmallIcon(android.R.drawable.stat_sys_download_done)
                                .setContentTitle(title)
                                .setContentText(body)
                                .setAutoCancel(true)
                                .build()
                            nm.notify(1001, n)
                            result.success(true)
                        } catch (e: Throwable) { result.error("notify", e.message, null) }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
