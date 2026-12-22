package com.drali302.azkari

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.SharedPreferences
import android.os.Build
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale
import java.util.concurrent.TimeUnit

/**
 * Last-resort path for the daily reminders.
 *
 * An alarm that the ROM has frozen never fires, but a periodic worker keeps
 * being rescheduled by the system, so it survives ColorOS far better. Every
 * fifteen minutes it checks whether a reminder's time has passed since the last
 * check and, if it has and nothing was posted today, posts the notification
 * itself. Delayed by a few minutes is acceptable for a daily reminder; silence
 * is not. The alarm path stays the fast one, and both share the notification id
 * and the "posted today" mark, so he never gets the same reminder twice.
 */
class ReminderWorker(context: Context, params: WorkerParameters) : Worker(context, params) {

    override fun doWork(): Result {
        try {
            // The timestamp is the proof that the watchdog is really running,
            // shown quietly on the reminders screen.
            applicationContext
                .getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .edit()
                .putLong("flutter.azkari_last_check", System.currentTimeMillis())
                .apply()
            checkAndPost(applicationContext)
        } catch (_: Exception) {
            // Never crash the worker; the next run tries again.
        }
        return Result.success()
    }

    companion object {
        private const val CHANNEL_ID = "azkari_reminders"
        private const val CHANNEL_NAME = "تذكيرات الأذكار"
        private const val PREFS = "FlutterSharedPreferences"
        private const val WORK_NAME = "azkari_reminder_watchdog"

        fun enqueue(context: Context) {
            // No initial delay: the first run must happen within a minute of the
            // app opening, because that run is the proof that background work is
            // allowed at all on this phone.
            val request = PeriodicWorkRequestBuilder<ReminderWorker>(15, TimeUnit.MINUTES)
                .setInitialDelay(0, TimeUnit.MINUTES)
                .build()
            WorkManager.getInstance(context).enqueueUniquePeriodicWork(
                WORK_NAME,
                ExistingPeriodicWorkPolicy.KEEP,
                request,
            )
        }

        private fun checkAndPost(context: Context) {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val raw = prefs.getString("flutter.app_settings_v1", null) ?: return
            val json = JSONObject(raw)
            val now = Calendar.getInstance()
            val today = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(now.time)

            postIfDue(
                context, prefs, json, today, now,
                enabledKey = "morningReminderEnabled",
                hourKey = "morningReminderHour",
                minuteKey = "morningReminderMinute",
                postedKey = "flutter.azkari_morning_posted",
                id = 1001,
                title = "أذكار الصباح",
                body = "حان وقت أذكار الصباح، بادر بذكر الله 🌅",
            )
            postIfDue(
                context, prefs, json, today, now,
                enabledKey = "eveningReminderEnabled",
                hourKey = "eveningReminderHour",
                minuteKey = "eveningReminderMinute",
                postedKey = "flutter.azkari_evening_posted",
                id = 1002,
                title = "أذكار المساء",
                body = "حان وقت أذكار المساء، اختم يومك بذكر الله 🌙",
            )
        }

        private fun postIfDue(
            context: Context,
            prefs: SharedPreferences,
            json: JSONObject,
            today: String,
            now: Calendar,
            enabledKey: String,
            hourKey: String,
            minuteKey: String,
            postedKey: String,
            id: Int,
            title: String,
            body: String,
        ) {
            if (!json.optBoolean(enabledKey, false)) return
            val hour = json.optInt(hourKey, -1)
            val minute = json.optInt(minuteKey, -1)
            if (hour < 0 || minute < 0) return

            val due = Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, hour)
                set(Calendar.MINUTE, minute)
                set(Calendar.SECOND, 0)
                set(Calendar.MILLISECOND, 0)
            }
            if (now.timeInMillis < due.timeInMillis) return
            if (prefs.getString(postedKey, null) == today) return

            prefs.edit().putString(postedKey, today).apply()
            show(context, id, title, body)
        }

        private fun show(context: Context, id: Int, title: String, body: String) {
            val manager =
                context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    CHANNEL_NAME,
                    NotificationManager.IMPORTANCE_HIGH,
                )
                channel.description = "تذكيرات أذكار الصباح والمساء اليومية"
                manager.createNotificationChannel(channel)
            }

            val launch = context.packageManager.getLaunchIntentForPackage(context.packageName)
            val pending = PendingIntent.getActivity(
                context,
                id,
                launch,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(context, CHANNEL_ID)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(context)
            }
            builder
                .setContentTitle(title)
                .setContentText(body)
                .setSmallIcon(R.drawable.ic_stat_azkari)
                .setAutoCancel(true)
                .setContentIntent(pending)

            manager.notify(id, builder.build())
        }
    }
}
