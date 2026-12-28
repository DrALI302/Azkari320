package com.drali302.azkari

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * The notification bar's buttons. It runs in the app's process but not its
 * Flutter engine, so it touches only the shared counter and re-posts the
 * notification and the widget; the app picks the new number up when it opens.
 */
class TasbeehActionReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            TasbeehBar.ACTION_ADD -> {
                TasbeehStore.increment(context)
                TasbeehBar.update(context)
                AzkariWidgetProvider.updateAll(context)
            }
            TasbeehBar.ACTION_RESET -> {
                TasbeehStore.resetProgress(context)
                TasbeehBar.update(context)
                AzkariWidgetProvider.updateAll(context)
            }
            TasbeehBar.ACTION_SHOW -> TasbeehBar.show(context)
            TasbeehBar.ACTION_HIDE -> TasbeehBar.hide(context)
        }
    }
}
