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

        val padding = (resources.displayMetrics.density * 22).toInt()
        val radius = (resources.displayMetrics.density * 20).toInt()

        // Our own art, drawn rather than shipped as a photo: a night sky that
        // warms towards the horizon, with a silhouette of a mosque and minaret.
        // It costs no download and no licence.
        val root = FrameLayout(this)
        root.addView(
            AdhanBackgroundView(this),
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
        )

        // --- the header: a white rounded bar with the prayer and a close X
        val header = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(padding, (padding * 0.6f).toInt(), padding, (padding * 0.6f).toInt())
            background = android.graphics.drawable.GradientDrawable().apply {
                cornerRadius = radius.toFloat()
                setColor(0xF7FFFFFF.toInt())
            }
        }
        val close = TextView(this).apply {
            text = "\u2715"
            textSize = 20f
            setTextColor(0xFF6B4A34.toInt())
            setPadding(padding / 2, 0, padding / 2, 0)
            setOnClickListener {
                stopPlayback()
                finish()
            }
        }
        header.addView(close)
        header.addView(
            TextView(this).apply {
                text = "أذان $prayer"
                textSize = 20f
                setTextColor(0xFF6B4A34.toInt())
                gravity = Gravity.CENTER
            },
            LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        )
        // A spacer the width of the X keeps the title centred.
        header.addView(TextView(this).apply { text = "  " })

        root.addView(
            header,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.TOP
            ).apply {
                setMargins(padding, padding * 2, padding, 0)
            }
        )

        // --- the adhan phrase, following the recording
        val phrase = TextView(this).apply {
            text = phrases[0]
            textSize = 34f
            setTextColor(0xFFFFF3D6.toInt())
            gravity = Gravity.CENTER
            setShadowLayer(8f, 0f, 2f, 0x99000000.toInt())
        }
        phraseView = phrase
        root.addView(
            phrase,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.CENTER
            ).apply { setMargins(padding, 0, padding, 0) }
        )

        // --- the bottom bar: who is reciting, and the play control
        val reciter = if (customPath.isNotEmpty()) "من موبايلك" else reciters[sound]
        val sentence = if (reciter != null) {
            "حان الآن موعد أذان $prayer بصوت $reciter"
        } else {
            "حان الآن موعد أذان $prayer"
        }

        val bottom = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(padding, padding / 2, padding, padding / 2)
            background = android.graphics.drawable.GradientDrawable().apply {
                cornerRadius = radius.toFloat()
                setColor(0xE6101B16.toInt())
            }
        }
        bottom.addView(
            TextView(this).apply {
                text = sentence
                textSize = 15f
                setTextColor(0xFFF3E6C8.toInt())
                gravity = Gravity.CENTER_VERTICAL or Gravity.RIGHT
                maxLines = 2
            },
            LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        )
        val playPause = TextView(this).apply {
            text = "\u23F8"
            textSize = 22f
            setTextColor(0xFFFFF3D6.toInt())
            gravity = Gravity.CENTER
            setPadding(padding, padding / 3, padding, padding / 3)
            setOnClickListener {
                val p = player ?: return@setOnClickListener
                try {
                    if (p.isPlaying) {
                        p.pause()
                        text = "\u25B6"
                    } else {
                        p.start()
                        text = "\u23F8"
                    }
                } catch (_: Exception) {
                    // If it cannot pause, leave it playing.
                }
            }
        }
        bottom.addView(playPause)

        root.addView(
            bottom,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.BOTTOM
            ).apply {
                setMargins(padding, 0, padding, padding * 2)
            }
        )

        setContentView(root)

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


/**
 * The adhan screen's backdrop: a night sky warming to sand at the horizon, a
 * crescent, and the silhouette of a mosque with a minaret. Drawn with a Canvas
 * so it is sharp on every screen and adds nothing to the APK.
 */
private class AdhanBackgroundView(context: android.content.Context) :
    android.view.View(context) {

    private val sky = android.graphics.LinearGradient(
        0f, 0f, 0f, 1200f,
        intArrayOf(0xFF0B1F2A.toInt(), 0xFF1D3B3A.toInt(), 0xFF6B5A3C.toInt(), 0xFFC89A5B.toInt()),
        floatArrayOf(0f, 0.45f, 0.78f, 1f),
        android.graphics.Shader.TileMode.CLAMP
    )
    private val paint = android.graphics.Paint(android.graphics.Paint.ANTI_ALIAS_FLAG)

    override fun onDraw(canvas: android.graphics.Canvas) {
        val w = width.toFloat()
        val h = height.toFloat()

        paint.shader = android.graphics.LinearGradient(
            0f, 0f, 0f, h,
            intArrayOf(
                0xFF0B1F2A.toInt(),
                0xFF1D3B3A.toInt(),
                0xFF6B5A3C.toInt(),
                0xFFC89A5B.toInt()
            ),
            floatArrayOf(0f, 0.45f, 0.78f, 1f),
            android.graphics.Shader.TileMode.CLAMP
        )
        canvas.drawRect(0f, 0f, w, h, paint)
        paint.shader = null

        // the crescent
        paint.color = 0x33FFF6DC
        canvas.drawCircle(w * 0.78f, h * 0.16f, w * 0.10f, paint)
        paint.color = 0xFF1D3B3A.toInt()
        canvas.drawCircle(w * 0.74f, h * 0.145f, w * 0.09f, paint)

        // the silhouette
        paint.color = 0xFF0A1512.toInt()
        val base = h * 0.80f
        // dome
        canvas.drawCircle(w * 0.30f, base - h * 0.055f, w * 0.115f, paint)
        canvas.drawRect(w * 0.185f, base - h * 0.055f, w * 0.415f, h, paint)
        // minaret
        canvas.drawRect(w * 0.62f, base - h * 0.20f, w * 0.655f, h, paint)
        canvas.drawCircle(w * 0.6375f, base - h * 0.205f, w * 0.035f, paint)
        canvas.drawRect(w * 0.628f, base - h * 0.245f, w * 0.647f, base - h * 0.20f, paint)
        // the ground
        canvas.drawRect(0f, base + h * 0.02f, w, h, paint)
    }
}
