package com.shalla.shalla_games

import android.bluetooth.BluetoothAdapter
import android.content.Context
import android.location.LocationManager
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
                    else -> result.notImplemented()
                }
            }
    }
}
