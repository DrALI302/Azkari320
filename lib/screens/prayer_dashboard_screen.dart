import 'dart:async';
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../l10n/app_strings.dart';
import '../widgets/clock_text.dart';
import '../services/day_context.dart';
import '../services/prayer_service.dart';
import '../services/storage_service.dart';
import '../services/wird_service.dart';
import 'prayer_settings_screen.dart';
import 'prayer_month_screen.dart';

/// Shown right after the splash: a digital mosque-clock style display with the
/// live clock, the countdown to the next prayer, today's adhan and iqama
/// times, and the Hijri and Gregorian dates.
class PrayerDashboardScreen extends StatefulWidget {
  final VoidCallback onContinue;
  final String? continueLabel;

  /// True when this screen is the app's own root: back then asks for a second
  /// press instead of dropping the user out of the app on the first one.
  final bool exitOnBack;

  const PrayerDashboardScreen({
    super.key,
    required this.onContinue,
    this.continueLabel,
    this.exitOnBack = false,
  });

  @override
  State<PrayerDashboardScreen> createState() => _PrayerDashboardScreenState();
}

class _PrayerDashboardScreenState extends State<PrayerDashboardScreen> {
  final _service = PrayerService.instance;
  PrayerSettings? _settings;
  DateTime _now = DateTime.now();
  Timer? _timer;
  DateTime? _lastBackPress;

  /// One line about where he stands today, and what belongs to this hour.
  String _status = '';
  DayMomentInfo? _moment;

  /// Second press within two seconds leaves the app, the first one only warns.
  void _handleBack() {
    final now = DateTime.now();
    final last = _lastBackPress;
    if (last != null && now.difference(last) < const Duration(seconds: 2)) {
      SystemNavigator.pop();
      return;
    }
    _lastBackPress = now;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(L.pick('اضغط رجوع تاني للخروج', "Press back again to exit")),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final s = await _service.load();
    if (mounted) setState(() => _settings = s);
    _loadStatus(s);
  }

  Future<void> _loadStatus(PrayerSettings s) async {
    try {
      final sections = await StorageService.instance.loadSections();
      await WirdService.instance.refresh(sections);
      final status = await WirdService.instance.statusLine(sections);
      if (!mounted) return;
      setState(() {
        _status = status;
        _moment = DayContext.now(s);
      });
    } catch (_) {
      // The dashboard works without it.
    }
  }

  /// The first thing on the screen: a sentence, not a menu.
  Widget _statusStrip(ThemeData theme) {
    final scheme = theme.colorScheme;
    final moment = _moment;
    if (_status.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: scheme.primary.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: scheme.primary.withValues(alpha: 0.22)),
        ),
        child: Row(
          children: [
            Icon(
              moment?.moment == DayMoment.idle
                  ? Icons.check_circle_outline_rounded
                  : (moment?.icon ?? Icons.circle_outlined),
              color: scheme.primary,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _status,
                style: GoogleFonts.cairo(
                  fontSize: 13,
                  height: 1.5,
                  color: scheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openSettings() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => const PrayerSettingsScreen()),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = _settings;

    return PopScope(
      canPop: !widget.exitOnBack,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || !widget.exitOnBack) return;
        _handleBack();
      },
      child: Scaffold(
      appBar: AppBar(
        title: Text(L.t('prayer.title')),
        actions: [
          IconButton(
            tooltip: L.t('prayer.monthTooltip'),
            onPressed: () => Navigator.push<void>(
              context,
              MaterialPageRoute(builder: (_) => const PrayerMonthScreen()),
            ),
            icon: const Icon(Icons.calendar_month_rounded),
          ),
          IconButton(
            tooltip: L.t('prayer.settingsTooltip'),
            onPressed: _openSettings,
            icon: const Icon(Icons.tune_rounded),
          ),
        ],
      ),
      body: settings == null
          ? const Center(child: CircularProgressIndicator())
          : _buildBody(context, theme, settings),
      ),
    );
  }

  Widget _buildBody(BuildContext context, ThemeData theme, PrayerSettings s) {
    final scheme = theme.colorScheme;
    final hijri = HijriDate.fromGregorian(_now, offset: s.hijriOffset);
    final today = _service.timesFor(_now, s);
    final next = _service.nextPrayer(_now, s);
    final remaining = next.time.difference(_now);

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            children: [
              _statusStrip(theme),
              _clockPanel(theme, s),
              const SizedBox(height: 12),
              _countdownPanel(theme, next, remaining),
              const SizedBox(height: 12),
              _weekdayRow(theme),
              const SizedBox(height: 12),
              _datesPanel(theme, hijri),
              const SizedBox(height: 12),
              _timesPanel(theme, s, today, next),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const PrayerMonthScreen()),
                ),
                icon: const Icon(Icons.calendar_month_rounded, size: 18),
                label: Text(L.t('prayer.monthButton'),
                    style: GoogleFonts.cairo(fontSize: 13)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: scheme.primary,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
              const SizedBox(height: 10),
              Center(
                child: Text(
                  s.cityGovernorate.isEmpty
                      ? s.cityName
                      : '${s.cityName} - ${s.cityGovernorate}',
                  style: GoogleFonts.cairo(
                      fontSize: 13,
                      color: scheme.onSurface.withValues(alpha: 0.6)),
                ),
              ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: widget.onContinue,
                icon: const Icon(Icons.grid_view_rounded),
                label: Text(widget.continueLabel ?? L.pick('القائمة', "Menu")),
                style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16)),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Big 12-hour clock with seconds and an AM/PM marker.
  Widget _clockPanel(ThemeData theme, PrayerSettings s) {
    final scheme = theme.colorScheme;
    final isPm = _now.hour >= 12;
    final hour12 = _now.hour % 12 == 0 ? 12 : _now.hour % 12;
    final hh = hour12.toString().padLeft(2, '0');
    final mm = _now.minute.toString().padLeft(2, '0');
    final ss = _now.second.toString().padLeft(2, '0');

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          colors: [scheme.primary, scheme.primary.withValues(alpha: 0.78)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('AM',
                  style: GoogleFonts.cairo(
                      fontSize: 12,
                      fontWeight: !isPm ? FontWeight.bold : FontWeight.w400,
                      color: scheme.onPrimary
                          .withValues(alpha: !isPm ? 1 : 0.5))),
              const SizedBox(height: 4),
              Text('PM',
                  style: GoogleFonts.cairo(
                      fontSize: 12,
                      fontWeight: isPm ? FontWeight.bold : FontWeight.w400,
                      color: scheme.onPrimary
                          .withValues(alpha: isPm ? 1 : 0.5))),
            ],
          ),
          const SizedBox(width: 14),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
            '$hh:$mm',
            textDirection: TextDirection.ltr,
            style: GoogleFonts.cairo(
              fontSize: 62,
              height: 1,
              fontWeight: FontWeight.w700,
              color: scheme.onPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          Padding(
            padding: const EdgeInsets.only(top: 22),
            child: Text(
              ss,
              textDirection: TextDirection.ltr,
              style: GoogleFonts.cairo(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: scheme.onPrimary.withValues(alpha: 0.75),
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _countdownPanel(
      ThemeData theme, PrayerEntry next, Duration remaining) {
    final scheme = theme.colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 18),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${L.t('prayer.next')}${_localName(next.key)}',
                    maxLines: 2,
                    style: GoogleFonts.cairo(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface.withValues(alpha: 0.75))),
                const SizedBox(height: 2),
                ClockText(next.time,
                    style: GoogleFonts.cairo(
                        fontSize: 12,
                        color: scheme.onSurface.withValues(alpha: 0.55))),
              ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              formatCountdown(remaining),
              textDirection: TextDirection.ltr,
              style: GoogleFonts.cairo(
                fontSize: 30,
                fontWeight: FontWeight.w700,
                color: scheme.primary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _weekdayRow(ThemeData theme) {
    final scheme = theme.colorScheme;
    final names = L.t('month.weekdays').split(',');
    // DateTime.weekday: Monday = 1 ... Sunday = 7, and this list starts on
    // Saturday, so the dot sits on (weekday + 1) % 7.
    final todayIndex = (_now.weekday + 1) % 7; // Saturday = 0
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var i = 0; i < names.length; i++)
          Expanded(
            child: Column(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i == todayIndex
                        ? scheme.primary
                        : scheme.onSurface.withValues(alpha: 0.25),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  names[i],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.cairo(
                    fontSize: 10.5,
                    fontWeight:
                        i == todayIndex ? FontWeight.bold : FontWeight.w400,
                    color: i == todayIndex
                        ? scheme.primary
                        : scheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _datesPanel(ThemeData theme, HijriDate hijri) {
    final scheme = theme.colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                children: [
                  Text(L.t('prayer.hijri'),
                      style: GoogleFonts.cairo(
                          fontSize: 11,
                          color: scheme.onSurface.withValues(alpha: 0.55))),
                  const SizedBox(height: 2),
                  Text(hijri.format(),
                      textAlign: TextAlign.center,
                      style: GoogleFonts.amiri(
                          fontSize: 20, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            Container(
              width: 1,
              height: 34,
              color: scheme.onSurface.withValues(alpha: 0.12),
            ),
            Expanded(
              child: Column(
                children: [
                  Text(L.t('prayer.gregorian'),
                      style: GoogleFonts.cairo(
                          fontSize: 11,
                          color: scheme.onSurface.withValues(alpha: 0.55))),
                  const SizedBox(height: 2),
                  Text(formatGregorian(_now),
                      textAlign: TextAlign.center,
                      style: GoogleFonts.cairo(
                          fontSize: 14, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The prayer's name in the chosen language; the English transliteration
  /// under it is only useful while the name itself is Arabic.
  String _localName(PrayerKey key) => L.t('prayer.${key.name}');

  Widget _timesPanel(ThemeData theme, PrayerSettings s,
      List<PrayerEntry> today, PrayerEntry next) {
    final scheme = theme.colorScheme;

    Widget header(String text) => Expanded(
          child: Center(
            child: Text(
              text,
              style: GoogleFonts.cairo(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: scheme.onSurface.withValues(alpha: 0.6)),
            ),
          ),
        );

    // This one table keeps its own right-to-left order in both languages: he
    // asked for الأذان on the right and الإقامة on the left, and the app's
    // left-to-right flow would otherwise put الأذان on the left.
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        child: Column(
          children: [
            Row(
              children: [
                header(L.t('prayer.adhan')),
                Expanded(flex: 2, child: Container()),
                header(L.t('prayer.iqama')),
              ],
            ),
            const SizedBox(height: 4),
            for (final e in today) ...[
              _prayerRow(theme, s, e, e.key == next.key),
              if (e != today.last)
                Divider(
                    height: 1,
                    color: scheme.onSurface.withValues(alpha: 0.07)),
            ],
          ],
        ),
      ),
      ),
    );
  }

  Widget _prayerRow(
      ThemeData theme, PrayerSettings s, PrayerEntry e, bool isNext) {
    final scheme = theme.colorScheme;
    final isSunrise = e.key == PrayerKey.sunrise;
    final iqama = isSunrise
        ? null
        : e.time.add(Duration(minutes: s.iqamaMinutesFor(e.key)));

    return Container(
      decoration: BoxDecoration(
        color: isNext ? scheme.primary.withValues(alpha: 0.09) : null,
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      child: Row(
        children: [
          Expanded(
            child: Center(
              child: ClockText(
                e.time,
                style: GoogleFonts.cairo(
                  fontSize: 15,
                  fontWeight: isNext ? FontWeight.bold : FontWeight.w600,
                  color: isNext ? scheme.primary : null,
                ),
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Column(
              children: [
                Text(
                  _localName(e.key),
                  style: GoogleFonts.amiri(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: isNext ? scheme.primary : null,
                  ),
                ),
                if (L.isArabic)
                  Text(
                  _englishName(e.key),
                  textDirection: TextDirection.ltr,
                  style: GoogleFonts.cairo(
                    fontSize: 8.5,
                    letterSpacing: 0.6,
                    color: scheme.onSurface.withValues(alpha: 0.5),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Center(
              child: iqama == null
                  ? Text('—',
                      style: GoogleFonts.cairo(
                          fontSize: 14,
                          color: scheme.onSurface.withValues(alpha: 0.35)))
                  : ClockText(
                      iqama,
                      style: GoogleFonts.cairo(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: scheme.onSurface.withValues(alpha: 0.8),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  static String _englishName(PrayerKey key) {
    switch (key) {
      case PrayerKey.fajr:
        return 'AL FAJR';
      case PrayerKey.sunrise:
        return "AI DHUH'A";
      case PrayerKey.dhuhr:
        return 'AL ZUHR';
      case PrayerKey.asr:
        return 'AL ASR';
      case PrayerKey.maghrib:
        return 'AL MAGRIB';
      case PrayerKey.isha:
        return 'AL ISHA';
    }
  }
}
