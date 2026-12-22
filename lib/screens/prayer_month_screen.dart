import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../l10n/app_strings.dart';
import '../services/prayer_service.dart';
import '../theme/app_theme.dart';


/// أوقات الشهر: the whole month as one table, the way he asked for it, instead
/// of a card that only says when the next month begins.
///
/// Every row is computed from the location and the calculation method already
/// saved in the prayer settings, with the same [PrayerService.timesFor] the
/// dashboard uses, so a row can never disagree with the header above it.
class PrayerMonthScreen extends StatefulWidget {
  const PrayerMonthScreen({super.key});

  @override
  State<PrayerMonthScreen> createState() => _PrayerMonthScreenState();
}

class _PrayerMonthScreenState extends State<PrayerMonthScreen> {
  final _service = PrayerService.instance;
  PrayerSettings? _settings;
  late DateTime _month;
  bool _hijri = false;

  /// DateTime.weekday runs Monday = 1 ... Sunday = 7, so the list starts on
  /// Sunday and `weekday % 7` picks the right name.
  /// Sunday-first, because DateTime.weekday runs Monday = 1 ... Sunday = 7.
  static List<String> get _weekdays =>
      L.t('month.weekdays').split(',');

  static List<String> get _gregMonths => L.t('month.gregMonths').split(',');

  static List<String> get _hijriMonths =>
      L.t('month.hijriMonths').split(',');

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
    _load();
  }

  Future<void> _load() async {
    final s = await _service.load();
    if (mounted) setState(() => _settings = s);
  }

  /// Arabic-Indic digits, the way the app writes numbers in Arabic text.
  static const _arabicDigits = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];

  String _ar(Object value) {
    final text = value.toString();
    final out = StringBuffer();
    for (final ch in text.split('')) {
      final d = int.tryParse(ch);
      out.write(d == null ? ch : _arabicDigits[d]);
    }
    return out.toString();
  }

  /// 24-hour clock, the way the month table reads in the reference.
  String _hhmm(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  void _shift(int months) {
    setState(() => _month = DateTime(_month.year, _month.month + months));
  }

  int get _daysInMonth => DateTime(_month.year, _month.month + 1, 0).day;

  String _title(PrayerSettings s) {
    if (!_hijri) return '${_gregMonths[_month.month - 1]} ${_month.year}';
    final first = HijriDate.fromGregorian(_month, offset: s.hijriOffset);
    final last = HijriDate.fromGregorian(
        DateTime(_month.year, _month.month, _daysInMonth),
        offset: s.hijriOffset);
    if (first.month == last.month && first.year == last.year) {
      return '${_hijriMonths[first.month - 1]} ${first.year} ${L.t('month.hijri')}';
    }
    return '${_hijriMonths[first.month - 1]} – ${_hijriMonths[last.month - 1]} ${last.year} ${L.t('month.hijri')}';
  }

  @override
  Widget build(BuildContext context) {
    final s = _settings;
    return Scaffold(
      backgroundColor: context.appGround,
      appBar: AppBar(
        title: Text(L.t('month.title')),
        backgroundColor: context.appPrimary,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: s == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                _locationCard(s),
                _calendarToggle(),
                _monthNav(s),
                _tableHeader(),
                Expanded(child: _table(s)),
              ],
            ),
    );
  }

  Widget _locationCard(PrayerSettings s) {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: context.appPrimary,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          const Icon(Icons.place_rounded, color: Colors.white, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.cityGovernorate.isEmpty
                      ? s.cityName
                      : '${s.cityName} - ${L.t('month.gov')}: ${s.cityGovernorate}',
                  style: GoogleFonts.cairo(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${kCalcMethods[s.method] ?? L.pick('طريقة الحساب', "Calculation method")}'
                  '${s.hanafi ? L.pick(' • العصر على المذهب الحنفي', " • Asr on the Hanafi school") : ''}',
                  style: GoogleFonts.cairo(
                    fontSize: 11.5,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _calendarToggle() {
    Widget option(String label, bool hijri) {
      final on = _hijri == hijri;
      return InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => setState(() => _hijri = hijri),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                on ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                size: 20,
                color: on ? context.appPrimary : context.appInkSoft,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: GoogleFonts.cairo(
                  fontSize: 13.5,
                  fontWeight: on ? FontWeight.w700 : FontWeight.w400,
                  color: on ? context.appPrimary : context.appInkSoft,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          option(L.t('month.greg'), false),
          const SizedBox(width: 14),
          option(L.t('month.hijri'), true),
        ],
      ),
    );
  }

  Widget _monthNav(PrayerSettings s) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 2, 8, 6),
      child: Row(
        children: [
          IconButton(
            tooltip: L.t('month.prev'),
            onPressed: () => _shift(-1),
            icon: Icon(Icons.chevron_right_rounded, color: context.appPrimary),
          ),
          Expanded(
            child: Text(
              _title(s),
              textAlign: TextAlign.center,
              style: GoogleFonts.cairo(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: context.appPrimary,
              ),
            ),
          ),
          IconButton(
            tooltip: L.t('month.next'),
            onPressed: () => _shift(1),
            icon: Icon(Icons.chevron_left_rounded, color: context.appPrimary),
          ),
        ],
      ),
    );
  }

  static const _flex = [13, 9, 12, 12, 12, 12, 12, 12];

  Widget _cell(
    String text, {
    required int index,
    bool header = false,
    bool bold = false,
    Color? color,
  }) {
    return Expanded(
      flex: _flex[index],
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 1),
        child: Text(
          text,
          textAlign: TextAlign.center,
          maxLines: 1,
          style: GoogleFonts.cairo(
            fontSize: header ? 11.5 : 11.5,
            fontWeight: header || bold ? FontWeight.w700 : FontWeight.w400,
            color: color ?? (header ? Colors.white : context.appInk),
          ),
        ),
      ),
    );
  }

  Widget _tableHeader() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10),
      padding: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        color: context.appPrimary,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < _flex.length; i++)
            _cell(
              [
                L.t('month.day'),
                L.t('month.date'),
                L.t('prayer.fajr'),
                L.t('prayer.sunrise'),
                L.t('prayer.dhuhr'),
                L.t('prayer.asr'),
                L.t('prayer.maghrib'),
                L.t('prayer.isha'),
              ][i],
              index: i,
              header: true,
            ),
        ],
      ),
    );
  }

  Widget _table(PrayerSettings s) {
    final today = DateTime.now();
    final rows = <Widget>[];
    for (var day = 1; day <= _daysInMonth; day++) {
      final date = DateTime(_month.year, _month.month, day);
      final times = _service.timesFor(date, s);
      final byKey = {for (final e in times) e.key: e.time};
      final isToday = date.year == today.year &&
          date.month == today.month &&
          date.day == today.day;
      final isFriday = date.weekday == DateTime.friday;
      final hijri = HijriDate.fromGregorian(date, offset: s.hijriOffset);

      final background = isToday
          ? context.appPrimary.withValues(alpha: 0.18)
          : isFriday
              ? context.appPrimary.withValues(alpha: 0.08)
              : (day.isEven ? context.appCard : context.appSoft);

      rows.add(
        Container(
          color: background,
          padding: const EdgeInsets.symmetric(vertical: 1),
          child: Row(
            children: [
              _cell(_weekdays[date.weekday % 7], index: 0, bold: isToday),
              _cell(_ar(_hijri ? hijri.day : date.day), index: 1, bold: isToday),
              for (var i = 0; i < 6; i++)
                _cell(
                  _hhmm(byKey[PrayerKey.values[i]]!),
                  index: 2 + i,
                  bold: isToday,
                ),
            ],
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(12)),
        border: Border.all(color: context.appPrimary.withValues(alpha: 0.25)),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            rows[i],
            if (i != rows.length - 1)
              Divider(height: 1, color: context.appPrimary.withValues(alpha: 0.12)),
          ],
        ],
      ),
    );
  }
}
