package com.baibhav.aurix

import android.Manifest
import android.content.ContentUris
import android.content.pm.PackageManager
import android.provider.CalendarContract
import android.view.WindowManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// FlutterFragmentActivity: needed for the fingerprint / face / PIN app lock.
class MainActivity : FlutterFragmentActivity() {
    private var pendingCalendar: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // "Hide AURIX in recent apps": blocks screenshots and the preview
        // in the app switcher while it is on.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "aurix/secure")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setSecure" -> {
                        val on = call.arguments as? Boolean ?: false
                        runOnUiThread {
                            if (on) {
                                window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                            } else {
                                window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                            }
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        // Home-screen widget (V2): redraw it after AURIX saves a new summary.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "aurix/widget")
            .setMethodCallHandler { call, result ->
                if (call.method == "refresh") {
                    AurixWidgetProvider.refresh(applicationContext)
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }

        // Phone calendar, read only (V2): today's and coming events in Planner.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "aurix/calendar")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasPermission" -> result.success(hasCalendar())
                    "requestPermission" -> {
                        if (hasCalendar()) {
                            result.success(true)
                        } else {
                            pendingCalendar?.success(false)
                            pendingCalendar = result
                            ActivityCompat.requestPermissions(
                                this, arrayOf(Manifest.permission.READ_CALENDAR), CALENDAR_REQUEST
                            )
                        }
                    }
                    "events" -> {
                        val from = (call.argument<Number>("from") ?: 0).toLong()
                        val to = (call.argument<Number>("to") ?: 0).toLong()
                        if (!hasCalendar()) {
                            result.success(emptyList<Map<String, Any>>())
                        } else {
                            Thread {
                                val list = try { readEvents(from, to) } catch (e: Exception) { emptyList() }
                                runOnUiThread { result.success(list) }
                            }.start()
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun hasCalendar() = ContextCompat.checkSelfPermission(
        this, Manifest.permission.READ_CALENDAR
    ) == PackageManager.PERMISSION_GRANTED

    private fun readEvents(from: Long, to: Long): List<Map<String, Any>> {
        val uri = CalendarContract.Instances.CONTENT_URI.buildUpon().also {
            ContentUris.appendId(it, from)
            ContentUris.appendId(it, to)
        }.build()
        val columns = arrayOf(
            CalendarContract.Instances.TITLE,
            CalendarContract.Instances.BEGIN,
            CalendarContract.Instances.END,
            CalendarContract.Instances.ALL_DAY,
            CalendarContract.Instances.CALENDAR_DISPLAY_NAME,
        )
        val out = mutableListOf<Map<String, Any>>()
        contentResolver.query(
            uri, columns, null, null, "${CalendarContract.Instances.BEGIN} ASC"
        )?.use { c ->
            while (c.moveToNext() && out.size < 300) {
                out.add(
                    mapOf(
                        "title" to (c.getString(0) ?: ""),
                        "start" to c.getLong(1),
                        "end" to c.getLong(2),
                        "allDay" to (c.getInt(3) == 1),
                        "calendar" to (c.getString(4) ?: ""),
                    )
                )
            }
        }
        return out
    }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == CALENDAR_REQUEST) {
            pendingCalendar?.success(
                grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            )
            pendingCalendar = null
        }
    }

    companion object {
        private const val CALENDAR_REQUEST = 4207
    }
}
