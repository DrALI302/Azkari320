import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../services/prayer_service.dart';
import '../l10n/app_strings.dart';


/// إعدادات رمضان: a suhoor reminder before Fajr and an iftar reminder at
/// Maghrib. The times come from the prayer times themselves, so they move with
/// the month instead of being fixed clock times that drift out of step.
class RamadanScreen extends StatefulWidget {
  const RamadanScreen({super.key});

  @override
  State<RamadanScreen> createState() => _RamadanScreenState();
}

class _RamadanScreenState extends State<RamadanScreen> {
  static const _suhoorId = 1210;
  static const _iftarId = 1211;

  final _service = PrayerService.instance;

  bool _loading = true;
  bool _suhoor = false;
  bool _iftar = false;
  int _minutesBefore = 30;
  PrayerSettings? _settings;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final settings = await _service.load();
    if (!mounted) return;
    setState(() {
      _suhoor = prefs.getBool('ramadan.suhoor') ?? false;
      _iftar = prefs.getBool('ramadan.iftar') ?? false;
      _minutesBefore = prefs.getInt('ramadan.minutes') ?? 30;
      _settings = settings;
      _loading = false;
    });
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('ramadan.suhoor', _suhoor);
    await prefs.setBool('ramadan.iftar', _iftar);
    await prefs.setInt('ramadan.minutes', _minutesBefore);
  }

  /// The next occurrence of [target] (Fajr or Maghrib) as a wall-clock time.
  TimeOfDay _nextTimeOf(PrayerKey key) {
    final settings = _settings!;
    final now = DateTime.now();
    final today = _service.timesFor(now, settings);
    final tomorrow =
        _service.timesFor(now.add(const Duration(days: 1)), settings);
    for (final e in [...today, ...tomorrow]) {
      if (e.key == key && e.time.isAfter(now)) {
        return TimeOfDay(hour: e.time.hour, minute: e.time.minute);
      }
    }
    return const TimeOfDay(hour: 5, minute: 0);
  }

  Future<void> _arm() async {
    // Suhoor: before Fajr, by the minutes he chose.
    if (_suhoor) {
      final fajr = _nextTimeOf(PrayerKey.fajr);
      final total = (fajr.hour * 60 + fajr.minute - _minutesBefore) % (24 * 60);
      await NotificationService.instance.scheduleSpecial(
        id: _suhoorId,
        channelId: 'azkari_suhoor_v1',
        channelName: L.pick('تذكير السحور', "Suhoor reminder"),
        time: TimeOfDay(hour: total ~/ 60, minute: total % 60),
        title: L.pick('السحور', "Suhoor"),
        body: L.pick('باقي $_minutesBefore دقيقة على أذان الفجر — تسحّر', "$_minutesBefore minutes to Fajr — have suhoor"),
      );
    } else {
      await NotificationService.instance.cancelSpecial(_suhoorId);
    }

    // Iftar: at Maghrib.
    if (_iftar) {
      final maghrib = _nextTimeOf(PrayerKey.maghrib);
      await NotificationService.instance.scheduleSpecial(
        id: _iftarId,
        channelId: 'azkari_iftar_v1',
        channelName: L.pick('تذكير الإفطار', "Iftar reminder"),
        time: maghrib,
        title: L.pick('الإفطار', "Iftar"),
        body: L.pick('حان وقت الإفطار، تقبّل الله صيامك', "It is time to break the fast — may Allah accept your fast"),
      );
    } else {
      await NotificationService.instance.cancelSpecial(_iftarId);
    }
  }

  Future<void> _update(void Function() change) async {
    setState(change);
    await _save();
    await _arm();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(L.pick('إعدادات رمضان', "Ramadan settings"),
            style:
                GoogleFonts.cairo(fontWeight: FontWeight.w600, fontSize: 17)),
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
                        title: Text(L.pick('تذكير السحور', "Suhoor reminder"),
                            style: GoogleFonts.cairo(fontSize: 14.5)),
                        subtitle: Text(
                          L.pick('قبل أذان الفجر بـ $_minutesBefore دقيقة', "$_minutesBefore minutes before Fajr"),
                          style: GoogleFonts.cairo(fontSize: 11.5),
                        ),
                        value: _suhoor,
                        onChanged: (v) => _update(() => _suhoor = v),
                      ),
                      if (_suhoor)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(L.pick('كم دقيقة قبل الفجر؟', "How many minutes before Fajr?"),
                                    style: GoogleFonts.cairo(fontSize: 13)),
                              ),
                              IconButton(
                                onPressed: _minutesBefore <= 5
                                    ? null
                                    : () => _update(
                                        () => _minutesBefore -= 5),
                                icon: const Icon(Icons.remove_circle_outline),
                              ),
                              Text('$_minutesBefore',
                                  style: GoogleFonts.cairo(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700)),
                              IconButton(
                                onPressed: _minutesBefore >= 90
                                    ? null
                                    : () => _update(
                                        () => _minutesBefore += 5),
                                icon: const Icon(Icons.add_circle_outline),
                              ),
                            ],
                          ),
                        ),
                      const Divider(height: 1),
                      SwitchListTile(
                        title: Text(L.pick('تذكير الإفطار', "Iftar reminder"),
                            style: GoogleFonts.cairo(fontSize: 14.5)),
                        subtitle: Text(
                          L.pick('مع أذان المغرب', "With the Maghrib adhan"),
                          style: GoogleFonts.cairo(fontSize: 11.5),
                        ),
                        value: _iftar,
                        onChanged: (v) => _update(() => _iftar = v),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      L.pick('الوقتان بيتحسبوا من مواقيت الصلاة بتاعتك، مش ساعة ثابتة، ', "Both times are worked out from your own prayer times, not a fixed clock, ") +
                      L.pick('فمع تغيّر المواقيت خلال الشهر التذكير بيفضل مظبوط.', "so the reminder stays right as the times shift through the month."),
                      style: GoogleFonts.cairo(
                          fontSize: 11.5, height: 1.6, color: context.appPrimary),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
