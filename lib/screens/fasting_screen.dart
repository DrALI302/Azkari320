import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/prayer_service.dart';
import '../theme/app_theme.dart';
import '../l10n/app_strings.dart';


class _Fast {
  final String id;
  final String title;
  const _Fast(this.id, this.title);
}

/// The optional fasts he listed, in his order.
final List<_Fast> _fasts = [
  _Fast('shawwal', L.pick('ستة أيام من شوال', "The six days of Shawwal")),
  _Fast('dhul_hijjah', L.pick('صيام التسع الأول من ذي الحجة', "Fasting the first nine days of Dhul-Hijjah")),
  _Fast('ashura', L.pick('تاسوعاء وعاشوراء من شهر الله المحرم', "Tasua and Ashura in Muharram")),
  _Fast('mon_thu', L.pick('صيام الاثنين والخميس', "Fasting Mondays and Thursdays")),
  _Fast('white_days', L.pick('صيام الثلاثة البيض', "Fasting the white days")),
  _Fast('dawud', L.pick('صيام داود عليه السلام', "The fast of Dawud, peace be upon him")),
];

/// صيام التطوع: the optional fasts with a switch each, kept on the device, and
/// the hijri date at the top. It records what he chose to fast. The virtue
/// cards in the reference app carry hadith text, and that needs a source I can
/// cite, so it is not invented here.
class FastingScreen extends StatefulWidget {
  const FastingScreen({super.key});

  @override
  State<FastingScreen> createState() => _FastingScreenState();
}

class _FastingScreenState extends State<FastingScreen> {
  final Map<String, bool> _on = {};
  bool _loading = true;
  int _hijriOffset = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final settings = await PrayerService.instance.load();
    if (!mounted) return;
    setState(() {
      for (final f in _fasts) {
        _on[f.id] = prefs.getBool('fasting.${f.id}') ?? false;
      }
      _hijriOffset = settings.hijriOffset;
      _loading = false;
    });
  }

  Future<void> _set(String id, bool value) async {
    setState(() => _on[id] = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('fasting.$id', value);
  }

  Future<void> _clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    for (final f in _fasts) {
      await prefs.setBool('fasting.${f.id}', false);
    }
    if (!mounted) return;
    setState(() {
      for (final f in _fasts) {
        _on[f.id] = false;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final hijri = HijriDate.fromGregorian(DateTime.now(), offset: _hijriOffset);
    final anyOn = _on.values.any((v) => v);
    return Scaffold(
      backgroundColor: context.appGround,
      appBar: AppBar(
        backgroundColor: context.appPrimary,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(L.pick('صيام التطوع', "Optional fasts"),
            style: GoogleFonts.cairo(fontWeight: FontWeight.w600)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    hijri.format(),
                    textAlign: TextAlign.center,
                    style: GoogleFonts.cairo(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: context.appPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Material(
                  color: Colors.white.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(16),
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    leading: Radio<bool>(
                      value: true,
                      groupValue: anyOn,
                      activeColor: context.appPrimary,
                      onChanged: (_) => _clearAll(),
                    ),
                    title: Text(
                      L.pick('إلغاء', "Cancel"),
                      style: GoogleFonts.cairo(
                        fontSize: 14.5,
                        color: context.appPrimary,
                      ),
                    ),
                    subtitle: Text(
                      L.pick('إيقاف كل الصيامات المختارة', "Turn off every selected fast"),
                      style: GoogleFonts.cairo(fontSize: 11.5),
                    ),
                    onTap: _clearAll,
                  ),
                ),
                const SizedBox(height: 14),
                for (final f in _fasts)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Material(
                      color: Colors.white.withValues(alpha: 0.75),
                      borderRadius: BorderRadius.circular(16),
                      child: SwitchListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        activeThumbColor: context.appPrimary,
                        title: Text(
                          f.title,
                          style: GoogleFonts.cairo(
                            fontSize: 14.5,
                            color: context.appPrimary,
                          ),
                        ),
                        value: _on[f.id] ?? false,
                        onChanged: (v) => _set(f.id, v),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
