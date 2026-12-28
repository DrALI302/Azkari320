package com.drali302.azkari

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.SystemClock
import android.widget.RemoteViews
import java.util.concurrent.TimeUnit

/**
 * The home-screen widget: the next prayer and how long until it, the day's
 * dhikr, his wird streak and one tap that adds to the tasbeeh.
 *
 * Everything it shows was computed by the app and written to its preferences,
 * because the prayer maths lives in Dart. The widget only reads and counts, so
 * a tap works with the app closed, and the count is the same one the app shows
 * the next time it opens.
 */
class AzkariWidgetProvider : AppWidgetProvider() {

    companion object {
        const val ACTION_TASBEEH = "com.drali302.azkari.WIDGET_TASBEEH"
        const val ACTION_TICK = "com.drali302.azkari.WIDGET_TICK"
        const val ACTION_REFRESH = "com.drali302.azkari.WIDGET_REFRESH"

        /** Fifteen minutes keeps the countdown honest without waking the phone often. */
        private const val TICK_MS = 15L * 60L * 1000L

        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, AzkariWidgetProvider::class.java)
            )
            ids.forEach { render(context, manager, it) }
        }

        fun scheduleTick(context: Context) {
            try {
                val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
                alarm.setInexactRepeating(
                    AlarmManager.RTC,
                    System.currentTimeMillis() + TICK_MS,
                    TICK_MS,
                    tickIntent(context),
                )
            } catch (_: Exception) {
                // A ROM that refuses the alarm still gets the 30-minute system update.
            }
        }

        fun cancelTick(context: Context) {
            try {
                val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
                alarm.cancel(tickIntent(context))
            } catch (_: Exception) {
            }
        }

        private fun tickIntent(context: Context): PendingIntent {
            val intent = Intent(context, AzkariWidgetProvider::class.java)
                .setAction(ACTION_TICK)
            return PendingIntent.getBroadcast(
                context,
                7001,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }

        /** «باقي 1 س 23 د» — minutes are enough for a tile this size. */
        private fun countdownText(atMillis: Long): String {
            if (atMillis <= 0L) return ""
            val left = atMillis - System.currentTimeMillis()
            if (left <= 0L) return "حان وقت الصلاة"
            val minutes = TimeUnit.MILLISECONDS.toMinutes(left)
            val hours = minutes / 60
            val mins = minutes % 60
            return if (hours > 0) "باقي $hours س $mins د" else "باقي $mins د"
        }

        private fun render(context: Context, manager: AppWidgetManager, id: Int) {
            try {
                val views = RemoteViews(context.packageName, R.layout.azkari_widget)
                val (name, at, clock) = TasbeehStore.nextPrayer(context)
                val state = TasbeehStore.read(context)
                val streak = TasbeehStore.wirdStreak(context)

                views.setTextViewText(R.id.widget_prayer, name)
                views.setTextViewText(R.id.widget_clock, clock)
                views.setTextViewText(R.id.widget_countdown, countdownText(at))
                views.setTextViewText(R.id.widget_hijri, TasbeehStore.hijriToday(context))
                views.setTextViewText(R.id.widget_weekday, TasbeehStore.weekdayToday(context))
                views.setTextViewText(R.id.widget_dhikr, TasbeehStore.dhikrOfTheDay(context))
                views.setTextViewText(R.id.widget_tasbeeh, "سبّح · ${state.current}")
                views.setTextViewText(
                    R.id.widget_streak,
                    if (streak > 0) "وردك: $streak ${if (streak == 1) "يوم" else "أيام"} ورا بعض"
                    else "ابدأ وردك النهاردة",
                )

                // The whole tile opens the app; the button counts without it.
                views.setOnClickPendingIntent(R.id.widget_root, openApp(context, "home"))
                views.setOnClickPendingIntent(R.id.widget_tasbeeh, tasbeehTap(context))
                views.setOnClickPendingIntent(R.id.widget_prayer, openApp(context, "prayer"))

                manager.updateAppWidget(id, views)
            } catch (_: Exception) {
                // Never let one bad render take the launcher's host process down.
            }
        }

        private fun openApp(context: Context, route: String): PendingIntent {
            val intent = Intent(context, MainActivity::class.java).apply {
                putExtra(MainActivity.EXTRA_ROUTE, route)
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            }
            return PendingIntent.getActivity(
                context,
                route.hashCode(),
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }

        private fun tasbeehTap(context: Context): PendingIntent {
            val intent = Intent(context, AzkariWidgetProvider::class.java)
                .setAction(ACTION_TASBEEH)
            return PendingIntent.getBroadcast(
                context,
                7002,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { render(context, manager, it) }
        scheduleTick(context)
    }

    override fun onEnabled(context: Context) {
        scheduleTick(context)
    }

    override fun onDisabled(context: Context) {
        cancelTick(context)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        when (intent.action) {
            ACTION_TICK, ACTION_REFRESH -> updateAll(context)
            ACTION_TASBEEH -> {
                TasbeehStore.increment(context)
                updateAll(context)
                // The notification bar, if it is on, must not lag behind a tap.
                TasbeehBar.update(context)
            }
        }
    }
}
