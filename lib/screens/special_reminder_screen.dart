import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/prayer_azkar.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../l10n/app_strings.dart';


/// One of the extra sections from المزيد: a daily reminder with its own switch
/// and time, and — where the text is sourced — the azkar that belong to it.
///
/// The azkar come from the same Hisn al-Muslim set the prayer azkar use, each
/// with the book's own reference under it. Nothing is written here that does not
/// have a citation.
class SpecialReminderScreen extends StatefulWidget {
  final String title;
  final String subtitle;
  final String body;
  final int notificationId;
  final String channelId;
  final String channelName;
  final TimeOfDay defaultTime;

  /// Ids from kPrayerZekrCategories whose entries belong on this page.
  final List<String> azkarCategoryIds;

  const SpecialReminderScreen({
    super.key,
    required this.title,
    required this.subtitle,
    required this.body,
    required this.notificationId,
    required this.channelId,
    required this.channelName,
    required this.defaultTime,
    this.azkarCategoryIds = const [],
  });

  @override
  State<SpecialReminderScreen> createState() => _SpecialReminderScreenState();
}

class _SpecialReminderScreenState extends State<SpecialReminderScreen> {
  bool _loading = true;
  bool _on = false;
  TimeOfDay _time = const TimeOfDay(hour: 20, minute: 0);

  String get _onKey => 'special.on.${widget.notificationId}';
  String get _timeKey => 'special.time.${widget.notificationId}';

  @override
  void initState() {
    super.initState();
    _time = widget.defaultTime;
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_timeKey);
    var time = widget.defaultTime;
    if (raw != null && raw.contains(':')) {
      final parts = raw.split(':');
      final h = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      if (h != null && m != null) time = TimeOfDay(hour: h, minute: m);
    }
    if (!mounted) return;
    setState(() {
      _on = prefs.getBool(_onKey) ?? false;
      _time = time;
      _loading = false;
    });
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_onKey, _on);
    await prefs.setString(_timeKey, '${_time.hour}:${_time.minute}');
  }

  Future<void> _arm() async {
    if (_on) {
      await NotificationService.instance.scheduleSpecial(
        id: widget.notificationId,
        channelId: widget.channelId,
        channelName: widget.channelName,
        time: _time,
        title: widget.title,
        body: widget.body,
      );
    } else {
      await NotificationService.instance.cancelSpecial(widget.notificationId);
    }
  }

  Future<void> _toggle(bool v) async {
    setState(() => _on = v);
    await _save();
    await _arm();
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time);
    if (picked == null) return;
    setState(() => _time = picked);
    await _save();
    await _arm();
  }

  String _clock(TimeOfDay t) {
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m ${t.hour < 12 ? (L.isArabic ? 'ص' : 'AM') : (L.isArabic ? 'م' : 'PM')}';
  }

  @override
  Widget build(BuildContext context) {
    final entries = <PrayerZekr>[
      for (final id in widget.azkarCategoryIds)
        for (final c in kPrayerZekrCategories)
          if (c.id == id) ...c.entries,
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title,
            style: GoogleFonts.cairo(fontWeight: FontWeight.w600, fontSize: 17)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                Card(
                  child: Column(
                    children: [
                      SwitchListTile(
                        title: Text(L.pick('التذكير اليومي', "Daily reminder"),
                            style: GoogleFonts.cairo(
                                fontSize: 14.5, fontWeight: FontWeight.w600)),
                        subtitle: Text(widget.subtitle,
                            style: GoogleFonts.cairo(
                                fontSize: 11.5, height: 1.5)),
                        value: _on,
                        onChanged: _toggle,
                      ),
                      ListTile(
                        title: Text(L.pick('الوقت', "Time"),
                            style: GoogleFonts.cairo(fontSize: 13)),
                        trailing: TextButton(
                          onPressed: _pickTime,
                          child: Text(_clock(_time),
                              style: GoogleFonts.cairo(fontSize: 14)),
                        ),
                      ),
                    ],
                  ),
                ),
                if (entries.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  for (final entry in entries)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                entry.text,
                                textAlign: TextAlign.right,
                                style: GoogleFonts.amiri(
                                    fontSize: 19, height: 1.9),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                entry.source,
                                textAlign: TextAlign.right,
                                style: GoogleFonts.cairo(
                                    fontSize: 11.5,
                                    height: 1.5,
                                    color: context.appPrimary.withValues(alpha: 0.85)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ],
            ),
    );
  }
}
