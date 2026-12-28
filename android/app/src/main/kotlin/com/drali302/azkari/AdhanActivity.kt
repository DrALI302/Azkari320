package com.drali302.azkari

import android.app.KeyguardManager
import android.content.Context
import android.content.Intent
import android.graphics.Typeface
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.os.Build
import android.os.Bundle
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.view.animation.AlphaAnimation
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import java.io.File
import java.util.concurrent.TimeUnit

/**
 * The full-screen adhan, and the prayer that follows it.
 *
 * It is a plain Android screen on purpose: it has to open and play when the app
 * is not running at all, which a Flutter route cannot promise. One screen runs
 * the whole prayer from start to finish:
 *
 *   the prayer name and its time, large, over a sky that belongs to that prayer;
 *   the adhan text scrolling line by line in step with the recording;
 *   when the recording ends, the iqama countdown for the mosque's own delay;
 *   and, once the iqama has passed, the post-prayer adhkar, which opens by
 *   itself instead of waiting to be found in a menu.
 *
 * The dua after the adhan sits one tap away the whole time.
 */
class AdhanActivity : android.app.Activity() {

    private var player: MediaPlayer? = null
    private var phraseViews = mutableListOf<TextView>()
    private var phraseScroll: ScrollView? = null
    private var adhanColumn: LinearLayout? = null
    private var iqamaCard: LinearLayout? = null
    private var iqamaView: TextView? = null
    private var iqamaCaption: TextView? = null
    private var afterView: LinearLayout? = null
    private val handler = android.os.Handler(android.os.Looper.getMainLooper())

    private var prayerAt = 0L
    private var iqamaMinutes = 15
    private var iqamaTarget = 0L
    private var iqamaStarted = false
    private var afterOpened = false

    /// The recordings he supplied, named on screen exactly as he named them.
    private val reciters = mapOf(
        "islam" to "إسلام صبحي",
        "qatami" to "ناصر القطامي",
        "jazi" to "محمد جازي",
        "omar" to "عمر هشام",
    )

    private val duaAfterAdhan =
        "اللَّهُمَّ رَبَّ هَذِهِ الدَّعْوَةِ التَّامَّةِ، وَالصَّلَاةِ الْقَائِمَةِ، " +
            "آتِ مُحَمَّدًا الْوَسِيلَةَ وَالْفَضِيلَةَ، وَابْعَثْهُ مَقَامًا مَحْمُودًا الَّذِي وَعَدْتَهُ.\n\n" +
            "وأنا أشهد أن لا إله إلا الله وحده لا شريك له، وأن محمدًا عبده ورسوله، " +
            "رضيت بالله ربًا وبالإسلام دينًا وبمحمد ﷺ نبيًا."

    /** The adhan as it is called in Egypt; Fajr adds the two «الصلاة خير من النوم». */
    private fun phrasesFor(prayer: String): List<String> {
        val list = mutableListOf<String>()
        repeat(2) { list.add("الله أكبر") }
        repeat(2) { list.add("أشهد أن لا إله إلا الله") }
        repeat(2) { list.add("أشهد أن محمدًا رسول الله") }
        repeat(2) { list.add("حي على الصلاة") }
        repeat(2) { list.add("حي على الفلاح") }
        if (prayer == "الفجر") {
            repeat(2) { list.add("الصلاة خير من النوم") }
        }
        repeat(2) { list.add("الله أكبر") }
        list.add("لا إله إلا الله")
        return list
    }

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
        prayerAt = intent.getLongExtra("prayerAt", 0L)
        iqamaMinutes = intent.getIntExtra("iqamaMinutes", 15).coerceIn(0, 120)

        val density = resources.displayMetrics.density
        val padding = (density * 22).toInt()
        val radius = (density * 20).toInt()
        val clock = if (prayerAt > 0L) clockOf(prayerAt) else ""

        val root = FrameLayout(this)
        root.addView(
            AdhanBackgroundView(this, prayer),
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
        )

        // --- the header: prayer name and time, and a close X
        val header = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(padding, (padding * 0.5f).toInt(), padding, (padding * 0.5f).toInt())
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

        val titles = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
        }
        titles.addView(
            TextView(this).apply {
                text = prayer
                textSize = 34f
                setTextColor(0xFF3E2A1B.toInt())
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                gravity = Gravity.CENTER
            }
        )
        if (clock.isNotEmpty()) {
            titles.addView(
                TextView(this).apply {
                    text = clock
                    textSize = 18f
                    setTextColor(0xFF6B4A34.toInt())
                    gravity = Gravity.CENTER
                }
            )
        }
        header.addView(
            titles,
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
            ).apply { setMargins(padding, padding * 2, padding, 0) }
        )

        // --- the adhan text, one line per phrase, the current one lit
        val column = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(padding, padding, padding, padding)
        }
        adhanColumn = column
        phrasesFor(prayer).forEachIndexed { index, phrase ->
            val line = TextView(this).apply {
                text = phrase
                textSize = 26f
                gravity = Gravity.CENTER
                setPadding(0, padding / 2, 0, padding / 2)
                setTextColor(0x66FFF3D6)
                setShadowLayer(6f, 0f, 2f, 0x99000000.toInt())
                alpha = 0.45f
            }
            phraseViews.add(line)
            column.addView(line)
        }

        val scroll = ScrollView(this).apply {
            isFillViewport = true
            addView(column)
        }
        phraseScroll = scroll
        root.addView(
            scroll,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                0,
                Gravity.CENTER
            ).apply {
                setMargins(padding, (padding * 6.2f).toInt(), padding, (padding * 5f).toInt())
                height = FrameLayout.LayoutParams.MATCH_PARENT
            }
        )

        // --- the iqama card, hidden until the adhan finishes
        val iqama = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            visibility = View.GONE
            setPadding(padding, padding, padding, padding)
            background = android.graphics.drawable.GradientDrawable().apply {
                cornerRadius = radius.toFloat()
                setColor(0xE6101B16.toInt())
            }
        }
        iqamaCard = iqama
        iqamaCaption = TextView(this).apply {
            text = "الإقامة بعد"
            textSize = 18f
            setTextColor(0xFFF3E6C8.toInt())
            gravity = Gravity.CENTER
        }
        iqamaView = TextView(this).apply {
            text = ""
            textSize = 44f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            setTextColor(0xFFFFF3D6.toInt())
            gravity = Gravity.CENTER
            setPadding(0, padding / 2, 0, padding / 2)
        }
        iqama.addView(iqamaCaption)
        iqama.addView(iqamaView)
        iqama.addView(duaButton(padding, radius))

        afterView = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER
            visibility = View.GONE
        }
        afterView!!.addView(
            TextView(this).apply {
                text = "أقيمت الصلاة — تقبل الله"
                textSize = 20f
                setTextColor(0xFFFFF3D6.toInt())
                gravity = Gravity.CENTER
                setPadding(0, padding / 2, 0, padding / 2)
            }
        )
        afterView!!.addView(
            actionButton("أذكار بعد الصلاة", padding, radius) { openPostPrayerAzkar() }
        )
        iqama.addView(afterView)

        root.addView(
            iqama,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.CENTER
            ).apply { setMargins(padding * 2, 0, padding * 2, 0) }
        )

        // --- the bottom bar: who is reciting, the dua, and play/pause
        val reciter = if (customPath.isNotEmpty()) "من موبايلك" else reciters[sound]
        val sentence = if (reciter != null) {
            "أذان $prayer بصوت $reciter"
        } else {
            "أذان $prayer"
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
        bottom.addView(
            TextView(this).apply {
                text = "دعاء الأذان"
                textSize = 14f
                setTextColor(0xFFFFF3D6.toInt())
                setPadding(padding, padding / 3, padding, padding / 3)
                setOnClickListener { showDua() }
            }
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
            ).apply { setMargins(padding, 0, padding, padding * 2) }
        )

        setContentView(root)

        play(sound, customPath, volume)
        // With no recording to follow (silent, or a file that will not open),
        // the text still walks so the screen is never a frozen sentence.
        if (player == null) walkPhrases(90000L)
    }

    private fun clockOf(millis: Long): String {
        val cal = java.util.Calendar.getInstance().apply { timeInMillis = millis }
        val hour = cal.get(java.util.Calendar.HOUR_OF_DAY)
        val minute = cal.get(java.util.Calendar.MINUTE)
        val h12 = if (hour % 12 == 0) 12 else hour % 12
        val suffix = if (hour < 12) "ص" else "م"
        return "$h12:${minute.toString().padStart(2, '0')} $suffix"
    }

    /**
     * Spreads the phrases over the recording's real length, weighted by how
     * long each phrase takes to say, so the line being read is the line on
     * screen rather than a guess every five seconds.
     */
    private fun walkPhrases(totalMillis: Long) {
        if (phraseViews.isEmpty()) return
        val weights = phrasesFor(intent.getStringExtra("prayer") ?: "الصلاة")
            .map { it.length.toFloat() + 6f }
        val sum = weights.sum()
        var at = 0L
        weights.forEachIndexed { index, weight ->
            handler.postDelayed({
                highlight(index)
            }, at)
            at += (totalMillis * (weight / sum)).toLong()
        }
        handler.postDelayed({ highlight(phraseViews.size - 1) }, at)
    }

    private fun highlight(index: Int) {
        phraseViews.forEachIndexed { i, view ->
            val current = i == index
            view.animate().alpha(if (current) 1f else 0.35f).setDuration(400).start()
            view.setTextColor(if (current) 0xFFFFF3D6.toInt() else 0x99FFF3D6.toInt())
            if (current) view.startAnimation(AlphaAnimation(0.4f, 1f).apply { duration = 500 })
        }
        phraseViews.getOrNull(index)?.let { line ->
            phraseScroll?.smoothScrollTo(0, (line.top - 120).coerceAtLeast(0))
        }
    }

    private fun duaButton(padding: Int, radius: Int): TextView =
        actionButton("دعاء بعد الأذان", padding, radius) { showDua() }

    private fun actionButton(label: String, padding: Int, radius: Int, onTap: () -> Unit): TextView =
        TextView(this).apply {
            text = label
            textSize = 16f
            gravity = Gravity.CENTER
            setTextColor(0xFF1B5E20.toInt())
            setPadding(padding, padding / 2, padding, padding / 2)
            background = android.graphics.drawable.GradientDrawable().apply {
                cornerRadius = radius.toFloat()
                setColor(0xFFF3E6C8.toInt())
            }
            setOnClickListener { onTap() }
        }

    private fun showDua() {
        val box = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(48, 40, 48, 24)
            background = android.graphics.drawable.GradientDrawable().apply {
                cornerRadius = 24f
                setColor(0xFF101B16.toInt())
            }
        }
        box.addView(
            TextView(this).apply {
                text = duaAfterAdhan
                textSize = 17f
                setTextColor(0xFFFFF3D6.toInt())
                setLineSpacing(8f, 1f)
            }
        )
        val dialog = android.app.Dialog(this)
        box.addView(
            TextView(this).apply {
                text = "تمام"
                textSize = 16f
                gravity = Gravity.CENTER
                setTextColor(0xFF1B5E20.toInt())
                setPadding(24, 16, 24, 16)
                background = android.graphics.drawable.GradientDrawable().apply {
                    cornerRadius = 18f
                    setColor(0xFFF3E6C8.toInt())
                }
                setOnClickListener { dialog.dismiss() }
            }
        )
        dialog.setContentView(box)
        dialog.window?.setBackgroundDrawableResource(android.R.color.transparent)
        dialog.show()
    }

    /**
     * The adhan ended: the screen becomes the iqama countdown, timed from the
     * prayer itself so a late-starting recording does not push the iqama.
     */
    private fun startIqama() {
        if (iqamaStarted) return
        iqamaStarted = true
        adhanColumn?.visibility = View.GONE
        phraseScroll?.visibility = View.GONE
        iqamaCard?.visibility = View.VISIBLE
        iqamaTarget = if (prayerAt > 0L) {
            prayerAt + TimeUnit.MINUTES.toMillis(iqamaMinutes.toLong())
        } else {
            System.currentTimeMillis() + TimeUnit.MINUTES.toMillis(iqamaMinutes.toLong())
        }
        tickIqama()
    }

    private fun tickIqama() {
        val left = iqamaTarget - System.currentTimeMillis()
        if (left <= 0L) {
            iqamaView?.text = "00:00"
            iqamaCaption?.text = "أقيمت الصلاة"
            afterView?.visibility = View.VISIBLE
            if (!afterOpened) {
                afterOpened = true
                // He asked for the post-prayer adhkar to come by themselves.
                handler.postDelayed({ openPostPrayerAzkar() }, 2500)
            }
            return
        }
        val minutes = TimeUnit.MILLISECONDS.toMinutes(left)
        val seconds = TimeUnit.MILLISECONDS.toSeconds(left) % 60
        iqamaView?.text = String.format("%02d:%02d", minutes, seconds)
        handler.postDelayed({ tickIqama() }, 1000)
    }

    private fun openPostPrayerAzkar() {
        try {
            val i = Intent(this, MainActivity::class.java).apply {
                putExtra(MainActivity.EXTRA_ROUTE, "prayer_azkar")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            }
            startActivity(i)
            finish()
        } catch (_: Exception) {
            // The button on screen still works if the app cannot be launched.
        }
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
                setOnCompletionListener { startIqama() }
                start()
                val length = try {
                    duration.toLong()
                } catch (_: Exception) {
                    0L
                }
                walkPhrases(if (length > 10000L) length else 90000L)
            }
        } catch (_: Exception) {
            player = null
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
 * The adhan screen's backdrop. The sky belongs to the prayer: dawn is cold blue
 * warming to rose, sunrise and sunset are orange, noon is a clean bright blue
 * with the sun high, the afternoon is soft and golden, and the two night prayers
 * are a dark sky with stars and a crescent. Drawn with a Canvas so it is sharp
 * on every screen and adds nothing to the APK.
 */
private class AdhanBackgroundView(context: android.content.Context, prayer: String) :
    android.view.View(context) {

    private val paint = android.graphics.Paint(android.graphics.Paint.ANTI_ALIAS_FLAG)
    private val isSunrise = prayer == "الشروق"
    private val isDhuhr = prayer == "الظهر"
    private val isAsr = prayer == "العصر"
    private val isMaghrib = prayer == "المغرب"
    private val isIsha = prayer == "العشاء"
    private val isFajr = prayer == "الفجر"

    private val skyColors: IntArray = when {
        isFajr -> intArrayOf(0xFF101B33.toInt(), 0xFF3A3F6B.toInt(), 0xFF8A6A8E.toInt(), 0xFFE0A177.toInt())
        isSunrise -> intArrayOf(0xFF2A2E52.toInt(), 0xFFB4653F.toInt(), 0xFFE9A05A.toInt(), 0xFFF7D9A0.toInt())
        isDhuhr -> intArrayOf(0xFF2E7EC4.toInt(), 0xFF63A9DD.toInt(), 0xFFA8CFEA.toInt(), 0xFFE6F1F8.toInt())
        isAsr -> intArrayOf(0xFF3F6FA0.toInt(), 0xFF8FA9BC.toInt(), 0xFFE0C48A.toInt(), 0xFFF3E2BC.toInt())
        isMaghrib -> intArrayOf(0xFF2B2A52.toInt(), 0xFF8E4436.toInt(), 0xFFD9762F.toInt(), 0xFFF4B45E.toInt())
        isIsha -> intArrayOf(0xFF060F1C.toInt(), 0xFF0E2033.toInt(), 0xFF17324A.toInt(), 0xFF2A4A5E.toInt())
        else -> intArrayOf(0xFF2E7EC4.toInt(), 0xFF63A9DD.toInt(), 0xFFA8CFEA.toInt(), 0xFFE6F1F8.toInt())
    }

    override fun onDraw(canvas: android.graphics.Canvas) {
        val w = width.toFloat()
        val h = height.toFloat()

        paint.shader = android.graphics.LinearGradient(
            0f, 0f, 0f, h,
            skyColors,
            floatArrayOf(0f, 0.45f, 0.75f, 1f),
            android.graphics.Shader.TileMode.CLAMP
        )
        canvas.drawRect(0f, 0f, w, h, paint)
        paint.shader = null

        val night = isIsha || isFajr
        val showSun = !night

        if (showSun) {
            // Low near the horizon at sunrise and sunset, high and small at noon.
            val low = isSunrise || isMaghrib || isAsr
            val cx = w * 0.72f
            val cy = if (low) h * 0.58f else h * 0.22f
            val r = if (low) w * 0.085f else w * 0.055f

            paint.shader = android.graphics.RadialGradient(
                cx, cy, r * 4.5f,
                intArrayOf(0x8CFFF3C4.toInt(), 0x00FFF3C4),
                floatArrayOf(0f, 1f),
                android.graphics.Shader.TileMode.CLAMP
            )
            canvas.drawCircle(cx, cy, r * 4.5f, paint)
            paint.shader = null
            paint.color = 0xFFFFF6D8.toInt()
            canvas.drawCircle(cx, cy, r, paint)
        }

        if (night) {
            // Stars first, so the moon sits over them.
            paint.color = 0x88FFF6DC.toInt()
            val rnd = java.util.Random(11)
            for (i in 0 until 70) {
                val x = rnd.nextFloat() * w
                val y = rnd.nextFloat() * h * 0.5f
                canvas.drawCircle(x, y, rnd.nextFloat() * 1.5f + 0.4f, paint)
            }

            // A crescent drawn as one shape: a disc with a second disc
            // subtracted, so it reads as a moon and not two circles.
            val cx = w * 0.76f
            val cy = h * 0.17f
            val r = w * 0.085f
            val outer = android.graphics.Path().apply {
                addOval(cx - r, cy - r, cx + r, cy + r, android.graphics.Path.Direction.CW)
            }
            val bite = android.graphics.Path().apply {
                val bx = cx + r * 0.55f
                val by = cy - r * 0.28f
                val br = r * 0.92f
                addOval(bx - br, by - br, bx + br, by + br, android.graphics.Path.Direction.CW)
            }
            val crescent = android.graphics.Path().apply {
                op(outer, bite, android.graphics.Path.Op.DIFFERENCE)
            }
            paint.color = 0xFFFFF6DC.toInt()
            canvas.drawPath(crescent, paint)
        }

        // The silhouette: dome, its wall, a minaret, and the ground.
        paint.color = 0xFF0A1512.toInt()
        val base = h * 0.80f
        canvas.drawCircle(w * 0.30f, base - h * 0.055f, w * 0.115f, paint)
        canvas.drawRect(w * 0.185f, base - h * 0.055f, w * 0.415f, h, paint)
        canvas.drawRect(w * 0.62f, base - h * 0.20f, w * 0.655f, h, paint)
        canvas.drawCircle(w * 0.6375f, base - h * 0.205f, w * 0.035f, paint)
        canvas.drawRect(w * 0.628f, base - h * 0.245f, w * 0.647f, base - h * 0.20f, paint)
        canvas.drawRect(0f, base + h * 0.02f, w, h, paint)
    }
}
