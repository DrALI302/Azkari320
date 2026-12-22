package com.drali302.azkari

import android.app.KeyguardManager
import android.content.Context
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.os.Build
import android.os.Bundle
import android.view.Gravity
import android.view.WindowManager
import android.view.animation.AlphaAnimation
import android.widget.Button
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import java.io.File

/**
 * The full-screen adhan. It is a plain Android screen on purpose: it has to
 * open and play when the app is not running at all, which a Flutter route
 * cannot promise. It shows the prayer, plays the chosen recording - a bundled
 * one or a file the user picked from his own phone - at the chosen volume, and
 * walks through the adhan phrases in time while it plays.
 */
class AdhanActivity : android.app.Activity() {

    private var player: MediaPlayer? = null
    private var phraseView: TextView? = null
    private var phraseIndex = 0
    private val handler = android.os.Handler(android.os.Looper.getMainLooper())

    /// The recordings he supplied, named on screen exactly as he named them.
    private val reciters = mapOf(
        "islam" to "إسلام صبحي",
        "qatami" to "ناصر القطامي",
        "jazi" to "محمد جازي",
        "omar" to "عمر هشام",
    )

    private val phrases = listOf(
        "الله أكبر",
        "الله أكبر",
        "أشهد أن لا إله إلا الله",
        "أشهد أن محمدًا رسول الله",
        "حي على الصلاة",
        "حي على الفلاح",
        "الله أكبر",
        "لا إله إلا الله",
    )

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
        val customPath = intent.getStringExtra("path") ?: ""
        val volume = intent.getFloatExtra("volume", 0.9f).coerceIn(0f, 1f)

        val padding = (resources.displayMetrics.density * 28).toInt()

        // A gradient background rather than a video: a looping video would add
        // tens of megabytes to the APK for a screen that is up for two minutes.
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            setPadding(padding, padding, padding, padding)
            background = android.graphics.drawable.GradientDrawable(
                android.graphics.drawable.GradientDrawable.Orientation.TOP_BOTTOM,
                intArrayOf(0xFF07281D.toInt(), 0xFF0E5B43.toInt(), 0xFF07281D.toInt())
            )
        }

        root.addView(
            TextView(this).apply {
                text = "حان وقت صلاة $prayer"
                textSize = 26f
                setTextColor(0xFFFFFFFF.toInt())
                gravity = Gravity.CENTER
            }
        )

        // Who is reciting, when it is one of his own recordings.
        val reciter = if (customPath.isNotEmpty()) "من موبايلك" else reciters[sound]
        if (reciter != null) {
            root.addView(
                TextView(this).apply {
                    text = "بصوت $reciter"
                    textSize = 16f
                    setTextColor(0xFFD9E8DF.toInt())
                    gravity = Gravity.CENTER
                    setPadding(0, (padding / 2), 0, 0)
                }
            )
        }

        val phrase = TextView(this).apply {
            text = phrases[0]
            textSize = 34f
            setTextColor(0xFFFFE9A8.toInt())
            gravity = Gravity.CENTER
            setPadding(0, padding, 0, padding)
        }
        phraseView = phrase
        root.addView(phrase)

        root.addView(
            TextView(this).apply {
                text = "الله أكبر — قم إلى الصلاة"
                textSize = 17f
                setTextColor(0xFFD9E8DF.toInt())
                gravity = Gravity.CENTER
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

        setContentView(FrameLayout(this).apply { addView(root) })

        play(sound, customPath, volume)
        advancePhrase()
    }

    /// Walks the phrases while the recording plays, so the screen follows the
    /// adhan instead of sitting on one line.
    private fun advancePhrase() {
        handler.postDelayed({
            phraseIndex = (phraseIndex + 1) % phrases.size
            phraseView?.apply {
                text = phrases[phraseIndex]
                startAnimation(AlphaAnimation(0f, 1f).apply { duration = 600 })
            }
            if (player?.isPlaying == true) advancePhrase()
        }, 5000)
    }

    private fun play(sound: String, customPath: String, volume: Float) {
        try {
            val custom = if (customPath.isNotEmpty()) File(customPath) else null
            player = if (custom != null && custom.exists() && custom.canRead()) {
                MediaPlayer().apply {
                    setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_ALARM)
                            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                            .build()
                    )
                    setDataSource(custom.absolutePath)
                    prepare()
                }
            } else {
                val resId = when (sound) {
                    "ccsa" -> R.raw.adhan_ccsa
                    "cc0", "custom" -> R.raw.adhan_cc0
                    "omar" -> resources.getIdentifier("adhan_omar", "raw", packageName)
                    "islam" -> resources.getIdentifier("adhan_islam", "raw", packageName)
                    "qatami" -> resources.getIdentifier("adhan_qatami", "raw", packageName)
                    "jazi" -> resources.getIdentifier("adhan_jazi", "raw", packageName)
                    else -> 0
                }
                // A missing personal recording falls back to the bundled clip
                // rather than leaving him in silence.
                if (resId == 0) {
                    MediaPlayer.create(this, R.raw.adhan_cc0)
                } else {
                    MediaPlayer.create(this, resId)
                }
            }
            player?.apply {
                setVolume(volume, volume)
                setOnCompletionListener { finish() }
                start()
            }
        } catch (_: Exception) {
            // No audio is better than a crash on a lock screen.
        }
    }

    private fun stopPlayback() {
        handler.removeCallbacksAndMessages(null)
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
