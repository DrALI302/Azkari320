import 'dart:async';
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/prayer_service.dart';
import 'prayer_settings_screen.dart';

/// Shown right after the splash: Hijri + Gregorian dates, today's prayer
/// times and a live countdown to the next prayer.
class PrayerDashboardScreen extends StatefulWidget {
  final VoidCallback onContinue;
  final String continueLabel;

  const PrayerDashboardScreen({
    super.key,
    required this.onContinue,
    this.continueLabel = 'الدخول إلى الأذكار',
  });

  @override
  State<PrayerDashboardScreen> createState() => _PrayerDashboardScreenState();
}

class _PrayerDashboardScreenState extends State<PrayerDashboardScreen> {
  final _service = PrayerService.instance;
  PrayerSettings? _settings;
  DateTime _now = DateTime.now();
  Timer? _timer;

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

    return Scaffold(
      appBar: AppBar(
        title: const Text('مواقيت الصلاة'),
        actions: [
          IconButton(
            tooltip: 'إعدادات المواقيت',
            onPressed: _openSettings,
            icon: const Icon(Icons.tune_rounded),
          ),
        ],
      ),
      body: settings == null
          ? const Center(child: CircularProgressIndicator())
          : _buildBody(context, theme, settings),
    );
  }

  Widget _buildBody(BuildContext context, ThemeData theme, PrayerSettings s) {
    final hijri = HijriDate.fromGregorian(_now, offset: s.hijriOffset);
    final today = _service.timesFor(_now, s);
    final next = _service.nextPrayer(_now, s);
    final remaining = next.time.difference(_now);
    final scheme = theme.colorScheme;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              // Dates
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: LinearGradient(
                    colors: [scheme.primary, scheme.primary.withValues(alpha: 0.75)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      weekdayName(_now),
                      style: GoogleFonts.cairo(
                          color: scheme.onPrimary.withValues(alpha: 0.85),
                          fontSize: 14),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      hijri.format(),
                      style: GoogleFonts.amiri(
                          color: scheme.onPrimary,
                          fontSize: 28,
                          fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      formatGregorian(_now),
                      style: GoogleFonts.cairo(
                          color: scheme.onPrimary.withValues(alpha: 0.9),
                          fontSize: 16),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // Next prayer
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Text('الصلاة القادمة',
                          style: GoogleFonts.cairo(
                              fontSize: 13,
                              color: scheme.onSurface.withValues(alpha: 0.6))),
                      const SizedBox(height: 4),
                      Text(
                        '${next.name} • ${formatClock(next.time)}',
                        style: GoogleFonts.cairo(
                            fontSize: 22, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        formatCountdown(remaining),
                        textDirection: TextDirection.ltr,
                        style: GoogleFonts.cairo(
                          fontSize: 40,
                          fontWeight: FontWeight.w800,
                          color: scheme.primary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      Text('متبقي على الأذان',
                          style: GoogleFonts.cairo(
                              fontSize: 12,
                              color: scheme.onSurface.withValues(alpha: 0.6))),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              // Times list
              Card(
                child: Column(
                  children: [
                    for (var i = 0; i < today.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      _timeRow(theme, today[i], today[i].key == next.key &&
                          next.time.day == _now.day),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  s.cityName,
                  style: GoogleFonts.cairo(
                      fontSize: 12,
                      color: scheme.onSurface.withValues(alpha: 0.55)),
                ),
              ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: widget.onContinue,
                icon: const Icon(Icons.menu_book_rounded),
                label: Text(widget.continueLabel),
                style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16)),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _timeRow(ThemeData theme, PrayerEntry e, bool isNext) {
    final scheme = theme.colorScheme;
    return Container(
      color: isNext ? scheme.primary.withValues(alpha: 0.1) : null,
      child: ListTile(
        leading: Icon(
          e.key == PrayerKey.sunrise
              ? Icons.wb_twilight_rounded
              : Icons.access_time_rounded,
          color: isNext ? scheme.primary : scheme.onSurface.withValues(alpha: 0.5),
        ),
        title: Text(
          e.name,
          style: GoogleFonts.cairo(
              fontWeight: isNext ? FontWeight.bold : FontWeight.w500),
        ),
        subtitle: e.isManual
            ? Text('وقت يدوي',
                style: GoogleFonts.cairo(fontSize: 11, color: scheme.primary))
            : null,
        trailing: Text(
          formatClock(e.time),
          style: GoogleFonts.cairo(
              fontSize: 16,
              fontWeight: isNext ? FontWeight.bold : FontWeight.w600,
              color: isNext ? scheme.primary : null),
        ),
      ),
    );
  }
}
