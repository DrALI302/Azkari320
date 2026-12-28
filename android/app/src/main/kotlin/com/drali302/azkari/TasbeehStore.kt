package com.drali302.azkari

import android.content.Context
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

/**
 * The tasbeeh count, stored in the same place Flutter keeps it so the widget,
 * the notification bar and the counter screen are one counter and not three.
 *
 * Flutter writes its preferences to "FlutterSharedPreferences" with every key
 * prefixed by "flutter.", and [key] holds the same JSON that
 * DigitalCounterService reads and writes in Dart. Both sides parse and rewrite
 * it, so a tap on the widget while the app is closed lands in the same place as
 * a tap inside the app.
 */
object TasbeehStore {
    private const val PREFS = "FlutterSharedPreferences"
    private const val KEY = "flutter.tasbeeh_counter_v1"

    data class State(
        val current: Int,
        val target: Int,
        val total: Int,
        val cycles: Int,
        val today: Int,
    )

    private fun todayKey(): String =
        SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())

    private fun readJson(context: Context): JSONObject {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(KEY, null)
        if (raw != null) {
            try {
                return JSONObject(raw)
            } catch (_: Exception) {
                // A malformed value is replaced rather than crashing the widget.
            }
        }
        return JSONObject()
            .put("currentCount", 0)
            .put("target", 33)
            .put("totalCount", 0)
            .put("cyclesCompleted", 0)
            .put("dailyCounts", JSONObject())
    }

    private fun writeJson(context: Context, json: JSONObject) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY, json.toString())
            .apply()
    }

    fun read(context: Context): State {
        val json = readJson(context)
        val days = json.optJSONObject("dailyCounts") ?: JSONObject()
        return State(
            current = json.optInt("currentCount", 0),
            target = json.optInt("target", 33).coerceAtLeast(1),
            total = json.optInt("totalCount", 0),
            cycles = json.optInt("cyclesCompleted", 0),
            today = days.optInt(todayKey(), 0),
        )
    }

    /** One tap: same rule as the app, a full cycle rolls the count back to 0. */
    fun increment(context: Context): State {
        val json = readJson(context)
        val target = json.optInt("target", 33).coerceAtLeast(1)
        var current = json.optInt("currentCount", 0) + 1
        var cycles = json.optInt("cyclesCompleted", 0)
        if (current >= target) {
            cycles += 1
            current = 0
        }
        json.put("currentCount", current)
        json.put("cyclesCompleted", cycles)
        json.put("totalCount", json.optInt("totalCount", 0) + 1)

        val days = json.optJSONObject("dailyCounts") ?: JSONObject()
        val key = todayKey()
        days.put(key, days.optInt(key, 0) + 1)
        json.put("dailyCounts", days)
        writeJson(context, json)
        return read(context)
    }

    /** «تصفير»: the in-progress count only, totals and history stay. */
    fun resetProgress(context: Context): State {
        val json = readJson(context)
        json.put("currentCount", 0)
        writeJson(context, json)
        return read(context)
    }

    /** Today's dhikr, written by the app for the widget to show. */
    fun dhikrOfTheDay(context: Context): String {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val text = prefs.getString("flutter.widget_dhikr", null)
        return if (text.isNullOrBlank()) "سبحان الله وبحمده، سبحان الله العظيم" else text
    }

    /** Consecutive days he finished his wird, written by the app. */
    fun wirdStreak(context: Context): Int {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        return prefs.getInt("flutter.widget_wird_streak", 0)
    }

    fun nextPrayer(context: Context): Triple<String, Long, String> {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val name = prefs.getString("flutter.widget_prayer_name", null) ?: "الصلاة القادمة"
        val at = prefs.getLong("flutter.widget_prayer_time", 0L)
        val clock = prefs.getString("flutter.widget_prayer_clock", null) ?: ""
        return Triple(name, at, clock)
    }

    fun hijriToday(context: Context): String {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        return prefs.getString("flutter.widget_hijri", null) ?: ""
    }

    fun weekdayToday(context: Context): String {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val saved = prefs.getString("flutter.widget_weekday", null)
        if (!saved.isNullOrBlank()) return saved
        val cal = Calendar.getInstance()
        val names = arrayOf(
            "الأحد", "الاثنين", "الثلاثاء", "الأربعاء", "الخميس", "الجمعة", "السبت",
        )
        return names[(cal.get(Calendar.DAY_OF_WEEK) - 1).coerceIn(0, 6)]
    }
}
