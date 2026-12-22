import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../services/prayer_service.dart';
import '../l10n/app_strings.dart';


/// ضبط مواقيت اقتراب الصلاة: one switch for the whole thing, then a row per
/// prayer with its own switch, its own number of minutes, and the prayer's time
/// underneath. The numbers are steppers, not a text field, because that is what
/// he pointed at and it cannot be typed wrong.
class ApproachScreen extends StatefulWidget {
  const ApproachScreen({super.key});

  @override
  State<ApproachScreen> createState() => _ApproachScreenState();
}

class _ApproachScreenState extends State<ApproachScreen> {
  final _service = PrayerService.instance;
  PrayerSettings? _s;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = await _service.load();
    if (!mounted) return;
    setState(() => _s = s);
  }

  Future<void> _update(PrayerSettings s) async {
    setState(() => _s = s);
    await _service.save(s);
    // The armed notices follow the switches, the same way the adhan does.
    await NotificationService.instance.syncApproach(s);
  }

  String _clock(DateTime t) {
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final m = t.minute.toString().padLeft(2, '0');
    final suffix = t.hour < 12 ? (L.isArabic ? 'ص' : 'AM') : (L.isArabic ? 'م' : 'PM');
    return '$h:$m $suffix';
  }

  Future<void> _setMinutes(PrayerKey key, int minutes) async {
    final s = _s!;
    final clamped = minutes.clamp(0, 120);
    final map = Map<String, int>.from(s.approachMinutes);
    map[key.name] = clamped;
    await _update(s.copyWith(approachMinutes: map));
  }

  Future<void> _setOn(PrayerKey key, bool on) async {
    final s = _s!;
    final map = Map<String, bool>.from(s.approachOn);
    map[key.name] = on;
    await _update(s.copyWith(approachOn: map));
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    return Scaffold(
      backgroundColor: context.appGround,
      appBar: AppBar(
        backgroundColor: context.appPrimary,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          L.pick('ضبط مواقيت اقتراب الصلاة', "Approach reminder settings"),
          style: GoogleFonts.cairo(fontWeight: FontWeight.w600, fontSize: 17),
        ),
      ),
      body: s == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                Material(
                  color: Colors.white.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(18),
                  child: Column(
                    children: [
                      SwitchListTile(
                        title: Text(
                          L.pick('اختيار التنبيه اقتراب الصلاة', "Approach reminder sound"),
                          style: GoogleFonts.cairo(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          s.approachEnabled
                              ? L.pick('التنبيه شغال — كل صلاة بوقتها', "The reminder is on — every prayer at its own time")
                              : L.pick('مقفول', "Off"),
                          style: GoogleFonts.cairo(fontSize: 12),
                        ),
                        value: s.approachEnabled,
                        activeThumbColor: context.appPrimary,
                        onChanged: (v) =>
                            _update(s.copyWith(approachEnabled: v)),
                      ),
                      if (s.approachEnabled)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                          child: Row(
                            children: [
                              Icon(Icons.info_outline_rounded,
                                  size: 16, color: context.appPrimary.withValues(alpha: 0.8)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  L.pick('التنبيه بيوصل قبل الأذان بالدقايق اللي تحددها ', "The reminder arrives the minutes you choose before the adhan ") +
                                  L.pick('لكل صلاة، على نفس مسار تنبيهات الأذان.', "for each prayer, on the same alert route as the adhan."),
                                  style: GoogleFonts.cairo(
                                    fontSize: 11.5,
                                    height: 1.6,
                                    color: context.appPrimary.withValues(alpha: 0.85),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                for (final entry in _todayTimes(s))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _PrayerApproachCard(
                      entry: entry,
                      enabled: s.approachEnabled,
                      on: s.approachOn[entry.key.name] ?? true,
                      minutes: s.approachMinutesFor(entry.key),
                      clock: _clock(entry.time),
                      onToggle: (v) => _setOn(entry.key, v),
                      onMinus: () => _setMinutes(
                          entry.key, s.approachMinutesFor(entry.key) - 5),
                      onPlus: () => _setMinutes(
                          entry.key, s.approachMinutesFor(entry.key) + 5),
                    ),
                  ),
              ],
            ),
    );
  }

  List<PrayerEntry> _todayTimes(PrayerSettings s) {
    final now = DateTime.now();
    final times = _service.timesFor(now, s);
    // His order: fajr, sunrise, dhuhr, asr, maghrib, isha.
    return times;
  }
}

class _PrayerApproachCard extends StatelessWidget {
  final PrayerEntry entry;
  final bool enabled;
  final bool on;
  final int minutes;
  final String clock;
  final ValueChanged<bool> onToggle;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  const _PrayerApproachCard({
    required this.entry,
    required this.enabled,
    required this.on,
    required this.minutes,
    required this.clock,
    required this.onToggle,
    required this.onMinus,
    required this.onPlus,
  });

  @override
  Widget build(BuildContext context) {
    final label = switch (entry.key) {
      PrayerKey.sunrise => L.pick('قبل شروق الشمس', "Before sunrise"),
      _ => L.pick('قبل أذان ${entry.name}', "Before the ${entry.name} adhan"),
    };
    final active = enabled && on;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: active ? 0.85 : 0.5),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: context.appPrimary.withValues(alpha: active ? 0.45 : 0.2),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  textAlign: TextAlign.right,
                  style: GoogleFonts.cairo(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: context.appPrimary,
                  ),
                ),
              ),
              Switch(
                value: on,
                activeThumbColor: context.appPrimary,
                onChanged: enabled ? onToggle : null,
              ),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _StepButton(
                icon: Icons.remove,
                onTap: active ? onMinus : null,
              ),
              SizedBox(
                width: 96,
                child: Column(
                  children: [
                    Text(
                      '$minutes',
                      style: GoogleFonts.cairo(
                        fontSize: 30,
                        height: 1.1,
                        fontWeight: FontWeight.w700,
                        color: active ? context.appPrimary : context.appPrimary.withValues(alpha: 0.45),
                      ),
                    ),
                    Text(
                      L.pick('دقيقة', "minutes"),
                      style: GoogleFonts.cairo(
                        fontSize: 11,
                        color: context.appPrimary.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              ),
              _StepButton(
                icon: Icons.add,
                onTap: active ? onPlus : null,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            clock,
            style: GoogleFonts.cairo(
              fontSize: 12,
              color: context.appPrimary.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;

  const _StepButton({required this.icon, this.onTap});

  @override
  Widget build(BuildContext context) {
    return IconButton.filledTonal(
      onPressed: onTap,
      icon: Icon(icon, size: 20),
      style: IconButton.styleFrom(
        backgroundColor: context.appPrimary.withValues(alpha: onTap == null ? 0.1 : 0.18),
        foregroundColor: context.appPrimary,
      ),
    );
  }
}
