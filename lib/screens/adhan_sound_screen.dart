import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../services/prayer_service.dart';
import '../l10n/app_strings.dart';


/// What sound the adhan plays, how loud, and whether the screen opens with it.
///
/// This lives on its own screen because those are the three rows he pointed at
/// in the settings list, and each one opens this page at its own section rather
/// than dropping him at the top of a long prayer-settings page.
enum AdhanSection { sound, volume, screen }

class AdhanSoundScreen extends StatefulWidget {
  final AdhanSection section;

  const AdhanSoundScreen({super.key, this.section = AdhanSection.sound});

  @override
  State<AdhanSoundScreen> createState() => _AdhanSoundScreenState();
}

class _AdhanSoundScreenState extends State<AdhanSoundScreen> {
  final _service = PrayerService.instance;
  final _scroll = ScrollController();
  final _soundKey = GlobalKey();
  final _volumeKey = GlobalKey();
  final _screenKey = GlobalKey();

  PrayerSettings? _s;
  bool? _fullScreenAllowed;
  List<String> _personalAdhanKeys = const [];

  static Map<String, String> get _reciters => {
    'islam': L.pick('إسلام صبحي', "Islam Sobhi"),
    'qatami': L.pick('ناصر القطامي', "Nasser Al-Qatami"),
    'jazi': L.pick('محمد جازي', "Mohamed Jazi"),
    'omar': L.pick('عمر هشام', "Omar Hisham"),
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// The settings are what the screen is for, so they are shown the moment they
  /// arrive. The two platform questions are asked afterwards and filled in when
  /// they answer: a channel that never answers must not leave the screen on a
  /// spinner, which is what one await for all three would do.
  Future<void> _load() async {
    final s = await _service.load();
    if (!mounted) return;
    setState(() => _s = s);
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _scrollTo(widget.section));

    try {
      final keys = await NotificationService.instance.personalAdhanKeys();
      if (mounted) setState(() => _personalAdhanKeys = keys);
    } catch (_) {
      // No personal recordings in this build: the licensed two remain.
    }
    try {
      final allowed =
          await NotificationService.instance.canUseFullScreenIntent();
      if (mounted) setState(() => _fullScreenAllowed = allowed);
    } catch (_) {
      // Unknown state: the row says so rather than blocking the screen.
    }
  }

  void _scrollTo(AdhanSection section) {
    final key = switch (section) {
      AdhanSection.sound => _soundKey,
      AdhanSection.volume => _volumeKey,
      AdhanSection.screen => _screenKey,
    };
    final ctx = key.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(ctx,
        duration: const Duration(milliseconds: 300), alignment: 0.05);
  }

  Future<void> _update(PrayerSettings s) async {
    setState(() => _s = s);
    await _service.save(s);
    await NotificationService.instance.syncAdhan(s);
  }

  List<DropdownMenuItem<String>> _soundItems(PrayerSettings s, PrayerKey key) {
    return [
      DropdownMenuItem(value: 'cc0', child: Text(L.pick('أذان (تسجيل ١)', "Adhan (recording 1)"))),
      DropdownMenuItem(value: 'ccsa', child: Text(L.pick('أذان (تسجيل ٢)', "Adhan (recording 2)"))),
      for (final k in _personalAdhanKeys)
        if (_reciters.containsKey(k))
          DropdownMenuItem(value: k, child: Text(L.pick('أذان — ${_reciters[k]}', "Adhan — ${_reciters[k]}"))),
      DropdownMenuItem(value: 'default', child: Text(L.pick('نغمة النظام', "System ringtone"))),
      DropdownMenuItem(value: 'silent', child: Text(L.pick('صامت', "Silent"))),
      if (s.customFileFor(key) != null)
        DropdownMenuItem(value: 'custom', child: Text(L.pick('من موبايلك', "From your phone"))),
    ];
  }

  String _soundValueFor(PrayerSettings s, PrayerKey key) {
    final saved = s.soundFor(key);
    final allowed = _soundItems(s, key).map((e) => e.value).toSet();
    return allowed.contains(saved) ? saved : 'cc0';
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          switch (widget.section) {
            AdhanSection.sound => L.pick('اختيار صوت الأذان', "Choosing the adhan sound"),
            AdhanSection.volume => L.pick('ضبط صوت الأذان', "Adhan volume"),
            AdhanSection.screen => L.pick('ضبط شاشة الأذان', "Adhan screen"),
          },
          style: GoogleFonts.cairo(fontWeight: FontWeight.w600, fontSize: 17),
        ),
      ),
      body: s == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                Card(
                  key: _soundKey,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(L.pick('اختيار صوت الأذان', "Choosing the adhan sound"),
                            style: GoogleFonts.cairo(
                                fontSize: 15, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 4),
                        Text(
                          L.pick('لكل صلاة صوتها. التسجيلات المرخّصة موجودة دائماً، ', "Each prayer has its own sound. The licensed recordings are always there, ") +
                          L.pick('وتسجيلاتك الخاصة تظهر في البيلد الشخصي.', "and your own recordings appear in the personal build."),
                          style: GoogleFonts.cairo(
                              fontSize: 11.5, height: 1.6, color: context.appPrimary),
                        ),
                        const SizedBox(height: 8),
                        for (final key in PrayerKey.values)
                          if (key != PrayerKey.sunrise)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 62,
                                    child: Text(
                                      kPrayerNames[key]!,
                                      style:
                                          GoogleFonts.cairo(fontSize: 13.5),
                                    ),
                                  ),
                                  Expanded(
                                    child: DropdownButton<String>(
                                      isExpanded: true,
                                      value: _soundValueFor(s, key),
                                      items: _soundItems(s, key),
                                      onChanged: (v) {
                                        if (v == null) return;
                                        final map =
                                            Map<String, String>.from(
                                                s.adhanSound);
                                        map[key.name] = v;
                                        _update(
                                            s.copyWith(adhanSound: map));
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  key: _volumeKey,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(L.pick('ضبط صوت الأذان', "Adhan volume"),
                            style: GoogleFonts.cairo(
                                fontSize: 15, fontWeight: FontWeight.w700)),
                        Text(
                          L.pick('مستوى صوت شاشة الأذان، منفصل عن صوت التنبيهات.', "The adhan screen volume, separate from the notification sound."),
                          style: GoogleFonts.cairo(
                              fontSize: 11.5, height: 1.6, color: context.appPrimary),
                        ),
                        Slider(
                          value: s.adhanVolume,
                          min: 0.1,
                          max: 1.0,
                          divisions: 9,
                          label: '${(s.adhanVolume * 100).round()}%',
                          onChanged: (v) =>
                              _update(s.copyWith(adhanVolume: v)),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  key: _screenKey,
                  child: Column(
                    children: [
                      SwitchListTile(
                        title: Text(L.pick('شاشة الأذان بملء الشاشة', "Full-screen adhan"),
                            style: GoogleFonts.cairo(fontSize: 14.5)),
                        subtitle: Text(
                          L.pick('بتفتح شاشة الأذان حتى لو التطبيق مقفول. لو النظام ', "Opens the adhan screen even when the app is closed. If the system ") +
                          L.pick('منعها، الإشعار بصوته بيوصل برضه.', "blocks it, the notification still arrives with its sound."),
                          style: GoogleFonts.cairo(
                              fontSize: 11.5, height: 1.5),
                        ),
                        value: s.adhanFullScreen,
                        onChanged: (v) =>
                            _update(s.copyWith(adhanFullScreen: v)),
                      ),
                      ListTile(
                        title: Text(L.pick('فتح شاشة الأذان مسموح من النظام', "The system allows the adhan screen"),
                            style: GoogleFonts.cairo(fontSize: 13)),
                        subtitle: Text(
                          _fullScreenAllowed == null
                              ? L.pick('بنقرأ الحالة…', "Reading the state…")
                              : (_fullScreenAllowed!
                                  ? L.pick('نعم — الشاشة هتفتح مع الأذان', "Yes — the screen will open with the adhan")
                                  : L.pick('لا — النظام مانع فتح الشاشة. الإشعار ', "No — the system blocks it. The notification ") +
                                      L.pick('بصوته هيوصل، بس الشاشة مش هتفتح.', "still arrives with its sound, but the screen will not open.")),
                          style: GoogleFonts.cairo(
                              fontSize: 11.5, height: 1.5),
                        ),
                        trailing: _fullScreenAllowed == false
                            ? TextButton(
                                onPressed: () async {
                                  await NotificationService.instance
                                      .openFullScreenIntentSettings();
                                  final allowed =
                                      await NotificationService.instance
                                          .canUseFullScreenIntent();
                                  if (mounted) {
                                    setState(
                                        () => _fullScreenAllowed = allowed);
                                  }
                                },
                                child: Text(L.pick('اسمح', "Allow"),
                                    style: GoogleFonts.cairo()),
                              )
                            : null,
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
