package com.drali302.azkari

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build

/**
 * The tasbeeh in the notification shade: a quiet, permanent notification with
 * «+1» and «تصفير», so he can count while reading, in a lecture, or in another
 * app without coming back here.
 *
 * The taps are handled by [TasbeehActionReceiver], which means the count keeps
 * working with the app closed. Its own channel is silent and low priority, so
 * it never makes a sound or covers the screen; it is a counter, not a message.
 */
object TasbeehBar {
    private const val CHANNEL_ID = "azkari_tasbeeh_bar"
    private const val NOTIF_ID = 4001

    const val ACTION_ADD = "com.drali302.azkari.TASBEEH_ADD"
    const val ACTION_RESET = "com.drali302.azkari.TASBEEH_RESET"
    const val ACTION_SHOW = "com.drali302.azkari.TASBEEH_SHOW"
    const val ACTION_HIDE = "com.drali302.azkari.TASBEEH_HIDE"

    /** Whether the bar is meant to be up; the app sets this when it opens. */
    private const val PREFS = "FlutterSharedPreferences"
    private const val PREF_KEY = "flutter.tasbeeh_bar_on"

    fun isWanted(context: Context): Boolean =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getBoolean(PREF_KEY, false)

    fun show(context: Context) {
        post(context)
    }

    fun hide(context: Context) {
        val manager =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.cancel(NOTIF_ID)
    }

    /** Re-post only when it should be visible, so a tap never resurrects it. */
    fun update(context: Context) {
        if (isWanted(context)) post(context)
    }

    private fun channel(context: Context): String {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return CHANNEL_ID
        val manager =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (manager.getNotificationChannel(CHANNEL_ID) == null) {
            val created = NotificationChannel(
                CHANNEL_ID,
                "عدّاد السبحة",
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "عدّاد المسبحة في شريط الإشعارات، بلا صوت"
                setShowBadge(false)
                enableVibration(false)
                enableLights(false)
                setSound(null, null)
            }
            manager.createNotificationChannel(created)
        }
        return CHANNEL_ID
    }

    private fun post(context: Context) {
        try {
            val state = TasbeehStore.read(context)
            val manager =
                context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

            val open = Intent(context, MainActivity::class.java).apply {
                putExtra(MainActivity.EXTRA_ROUTE, "tasbeeh")
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            }
            val content = PendingIntent.getActivity(
                context,
                4101,
                open,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )

            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Notification.Builder(context, channel(context))
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(context).setPriority(Notification.PRIORITY_LOW)
            }

            builder
                .setSmallIcon(R.drawable.ic_stat_azkari)
                .setContentTitle("المسبحة · ${state.current} / ${state.target}")
                .setContentText("النهاردة ${state.today} — دورات ${state.cycles}")
                .setContentIntent(content)
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .setShowWhen(false)
                .setAutoCancel(false)
                .addAction(action(context, "+1", ACTION_ADD, 4102))
                .addAction(action(context, "تصفير", ACTION_RESET, 4103))

            manager.notify(NOTIF_ID, builder.build())
        } catch (_: Exception) {
            // A refused notification must not break the tap that asked for it.
        }
    }

    private fun action(
        context: Context,
        title: String,
        action: String,
        code: Int,
    ): Notification.Action {
        val intent = Intent(context, TasbeehActionReceiver::class.java).setAction(action)
        val pending = PendingIntent.getBroadcast(
            context,
            code,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        return Notification.Action.Builder(null, title, pending).build()
    }
}
