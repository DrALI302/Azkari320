package com.drali302.azkari

import android.app.KeyguardManager
import android.content.Context
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView

/**
 * The full-screen adhan. It is a plain Android screen on purpose: it has to
 * open and play when the app is not running at all, which a Flutter route
 * cannot promise. It shows the prayer, plays the chosen recording at the
 * chosen volume, and stops on its own at the end or on the button.
 */
class AdhanActivity : android.app.Activity() {

    private var player: MediaPlayer? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
            (getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager)
                .requestDismissKeyguard(this, null)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                    WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD
            )
        }
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)

        val prayer = intent.getStringExtra("prayer") ?: "الصلاة"
        val sound = intent.getStringExtra("sound") ?: "cc0"
        val volume = intent.getFloatExtra("volume", 0.9f).coerceIn(0f, 1f)

        val padding = (resources.displayMetrics.density * 28).toInt()
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(padding, padding, padding, padding)
            setBackgroundColor(0xFF0B3D2E.toInt())
        }
        root.addView(
            TextView(this).apply {
                text = "حان وقت صلاة $prayer"
                textSize = 26f
                setTextColor(0xFFFFFFFF.toInt())
                gravity = android.view.Gravity.CENTER
            }
        )
        root.addView(
            TextView(this).apply {
                text = "الله أكبر — قم إلى الصلاة"
                textSize = 18f
                setTextColor(0xFFD9E8DF.toInt())
                gravity = android.view.Gravity.CENTER
                setPadding(0, padding / 2, 0, padding)
            }
        )
        root.addView(
            Button(this).apply {
                text = "إيقاف الأذان"
                setOnClickListener {
                    stopPlayback()
                    finish()
                }
            }
        )
        setContentView(root)

        play(sound, volume)
    }

    private fun play(sound: String, volume: Float) {
        val resId = when (sound) {
            "ccsa" -> R.raw.adhan_ccsa
            "cc0" -> R.raw.adhan_cc0
            else -> return
        }
        try {
            player = MediaPlayer.create(this, resId)?.apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                        .build()
                )
                setVolume(volume, volume)
                setOnCompletionListener { finish() }
                start()
            }
        } catch (_: Exception) {
            // No audio is better than a crash on a lock screen.
        }
    }

    private fun stopPlayback() {
        try {
            player?.stop()
            player?.release()
        } catch (_: Exception) {
            // Already gone.
        }
        player = null
    }

    override fun onDestroy() {
        stopPlayback()
        super.onDestroy()
    }
}
