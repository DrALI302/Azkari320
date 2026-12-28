package com.drali302.azkari

import android.app.NotificationManager
import android.content.Intent
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * Two things Flutter cannot read on its own and that decide whether a
 * reminder actually fires on aggressive Android skins (ColorOS, MIUI):
 * whether the app is exempt from battery optimisation, and a way to open
 * that settings screen for the user.
 */
class MainActivity : FlutterActivity(), SensorEventListener {
    private val channelName = "azkari/power"
    private val compassChannelName = "azkari/compass"
    private val widgetChannelName = "azkari/widget"

    /**
     * A tap on the widget or the tasbeeh bar lands here with a route, because
     * the app may have been closed when the tap happened. Flutter asks for it
     * once it is up, and again through [widgetChannel] when it is already
     * running.
     */
    private var widgetChannel: MethodChannel? = null
    private var pendingRoute: String? = null

    companion object {
        const val EXTRA_ROUTE = "azkari_route"
    }

    private fun routeFrom(intent: Intent?): String? = intent?.getStringExtra(EXTRA_ROUTE)

    private var compassSink: EventChannel.EventSink? = null
    private var sensorManager: SensorManager? = null
    private val gravity = FloatArray(3)
    private val geomagnetic = FloatArray(3)
    private var haveGravity = false
    private var haveGeomagnetic = false

    /**
     * Compass heading. Android's own rotation matrix and getOrientation do the
     * maths, so the heading is the same one a compass app on the device shows.
     */
    private fun startCompass() {
        val manager = getSystemService(SENSOR_SERVICE) as SensorManager
        sensorManager = manager
        val rotation = manager.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
        if (rotation != null) {
            manager.registerListener(this, rotation, SensorManager.SENSOR_DELAY_UI)
            return
        }
        manager.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)?.let {
            manager.registerListener(this, it, SensorManager.SENSOR_DELAY_UI)
        }
        manager.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD)?.let {
            manager.registerListener(this, it, SensorManager.SENSOR_DELAY_UI)
        }
    }

    private fun stopCompass() {
        sensorManager?.unregisterListener(this)
        sensorManager = null
        haveGravity = false
        haveGeomagnetic = false
    }

    override fun onSensorChanged(event: SensorEvent) {
        when (event.sensor.type) {
            Sensor.TYPE_ROTATION_VECTOR -> {
                val r = FloatArray(9)
                SensorManager.getRotationMatrixFromVector(r, event.values)
                val o = FloatArray(3)
                SensorManager.getOrientation(r, o)
                var deg = Math.toDegrees(o[0].toDouble())
                deg = (deg + 360.0) % 360.0
                compassSink?.success(deg)
            }
            Sensor.TYPE_ACCELEROMETER -> {
                System.arraycopy(event.values, 0, gravity, 0, 3)
                haveGravity = true
                emitFromGravityAndField()
            }
            Sensor.TYPE_MAGNETIC_FIELD -> {
                System.arraycopy(event.values, 0, geomagnetic, 0, 3)
                haveGeomagnetic = true
                emitFromGravityAndField()
            }
        }
    }

    private fun emitFromGravityAndField() {
        if (!haveGravity || !haveGeomagnetic) return
        val r = FloatArray(9)
        val i = FloatArray(9)
        if (!SensorManager.getRotationMatrix(r, i, gravity, geomagnetic)) return
        val o = FloatArray(3)
        SensorManager.getOrientation(r, o)
        var deg = Math.toDegrees(o[0].toDouble())
        deg = (deg + 360.0) % 360.0
        compassSink?.success(deg)
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}


    override fun onCreate(savedInstanceState: Bundle?) {
        pendingRoute = routeFrom(intent)
        super.onCreate(savedInstanceState)
        try {
            ReminderWorker.enqueue(this)
        } catch (_: Exception) {
            // A missing WorkManager must not stop the app from opening.
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val route = routeFrom(intent)
        if (route != null) {
            pendingRoute = route
            widgetChannel?.invokeMethod("route", route)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val widgetChannelRef =
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, widgetChannelName)
        widgetChannelRef.setMethodCallHandler { call, result ->
                when (call.method) {
                    "updateWidgets" -> {
                        AzkariWidgetProvider.updateAll(this)
                        result.success(true)
                    }
                    "showTasbeehBar" -> {
                        TasbeehBar.show(this)
                        result.success(true)
                    }
                    "hideTasbeehBar" -> {
                        TasbeehBar.hide(this)
                        result.success(true)
                    }
                    "refreshTasbeehBar" -> {
                        TasbeehBar.update(this)
                        result.success(true)
                    }
                    "consumeRoute" -> {
                        val route = pendingRoute
                        pendingRoute = null
                        result.success(route)
                    }
                    else -> result.notImplemented()
                }
        }
        widgetChannel = widgetChannelRef
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, compassChannelName)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    compassSink = events
                    startCompass()
                }

                override fun onCancel(arguments: Any?) {
                    stopCompass()
                    compassSink = null
                }
            })
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isIgnoringBatteryOptimizations" -> {
                        val pm = getSystemService(POWER_SERVICE) as PowerManager
                        result.success(pm.isIgnoringBatteryOptimizations(packageName))
                    }
                    "openBatteryOptimizationSettings" -> {
                        try {
                            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                                Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                                    data = Uri.parse("package:$packageName")
                                }
                            } else {
                                Intent(Settings.ACTION_SETTINGS)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            // Some ROMs refuse the direct request; fall back to the app settings page.
                            try {
                                startActivity(
                                    Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                        data = Uri.parse("package:$packageName")
                                    }
                                )
                                result.success(true)
                            } catch (e2: Exception) {
                                result.error("unavailable", e2.message, null)
                            }
                        }
                    }
                    "openExactAlarmSettings" -> {
                        try {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                                startActivity(
                                    Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                                        data = Uri.parse("package:$packageName")
                                    }
                                )
                            } else {
                                startActivity(
                                    Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                        data = Uri.parse("package:$packageName")
                                    }
                                )
                            }
                            result.success(true)
                        } catch (e: Exception) {
                            try {
                                startActivity(
                                    Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                        data = Uri.parse("package:$packageName")
                                    }
                                )
                                result.success(true)
                            } catch (e2: Exception) {
                                result.error("unavailable", e2.message, null)
                            }
                        }
                    }
                    "hasPersonalAdhan" -> {
                        val id = resources.getIdentifier("adhan_omar", "raw", packageName)
                        result.success(id != 0)
                    }
                    "personalAdhanKeys" -> {
                        // Only the recordings actually compiled into this build,
                        // so the picker never offers a name with no file behind it.
                        val keys = listOf("islam", "qatami", "jazi", "omar")
                        result.success(keys.filter {
                            resources.getIdentifier("adhan_$it", "raw", packageName) != 0
                        })
                    }
                    "canUseFullScreenIntent" -> {
                        try {
                            if (Build.VERSION.SDK_INT >= 34) {
                                val nm = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
                                result.success(nm.canUseFullScreenIntent())
                            } else {
                                result.success(true)
                            }
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                    "openFullScreenIntentSettings" -> {
                        try {
                            if (Build.VERSION.SDK_INT >= 34) {
                                startActivity(
                                    Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT).apply {
                                        data = Uri.parse("package:$packageName")
                                    }
                                )
                            } else {
                                startActivity(
                                    Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                                        putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                                    }
                                )
                            }
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                    "showAdhanScreen" -> {
                        try {
                            val i = Intent(this, AdhanActivity::class.java).apply {
                                putExtra("prayer", call.argument<String>("prayer") ?: "الصلاة")
                                putExtra("sound", call.argument<String>("sound") ?: "cc0")
                                putExtra("path", call.argument<String>("path") ?: "")
                                putExtra(
                                    "volume",
                                    (call.argument<Double>("volume") ?: 0.9).toFloat()
                                )
                                putExtra(
                                    "prayerAt",
                                    (call.argument<Number>("prayerAt") ?: 0L).toLong()
                                )
                                putExtra(
                                    "iqamaMinutes",
                                    (call.argument<Number>("iqamaMinutes") ?: 15).toInt()
                                )
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(i)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("unavailable", e.message, null)
                        }
                    }
                    "standbyBucket" -> {
                        try {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                                val usm = getSystemService(USAGE_STATS_SERVICE) as android.app.usage.UsageStatsManager
                                result.success(usm.appStandbyBucket)
                            } else {
                                result.success(-1)
                            }
                        } catch (e: Exception) {
                            result.success(-1)
                        }
                    }
                    "timeZoneName" -> {
                        result.success(java.util.TimeZone.getDefault().id)
                    }
                    "installerSource" -> {
                        try {
                            val installer = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                                packageManager.getInstallSourceInfo(packageName).installingPackageName
                            } else {
                                @Suppress("DEPRECATION")
                                packageManager.getInstallerPackageName(packageName)
                            }
                            result.success(installer ?: "unknown")
                        } catch (e: Exception) {
                            result.success("unknown")
                        }
                    }
                    "areNotificationsEnabled" -> {
                        val nm = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
                        result.success(nm.areNotificationsEnabled())
                    }
                    "openNotificationSettings" -> {
                        try {
                            startActivity(
                                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                                    putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                                }
                            )
                            result.success(true)
                        } catch (e: Exception) {
                            try {
                                startActivity(
                                    Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                                        data = Uri.parse("package:$packageName")
                                    }
                                )
                                result.success(true)
                            } catch (e2: Exception) {
                                result.error("unavailable", e2.message, null)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
