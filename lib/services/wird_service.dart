import 'package:shared_preferences/shared_preferences.dart';

import '../models/section.dart';
import 'storage_service.dart';

/// His wird: the morning and evening adhkar, and whether each day was finished.
///
/// The record is one line per day, written when the app notices that both
/// sections are complete. A day he missed can be caught up once («الحقها»)
/// rather than silently breaking the count, because a streak that punishes an
/// honest miss stops being a motivator and starts being a reason to close the
/// app.
class WirdService {
  WirdService._();
  static final WirdService instance = WirdService._();

  static const _key = 'wird_days_v1';
  static const _catchUpKey = 'wird_catchup_days_v1';

  String _dateKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  Future<Set<String>> _load() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_key) ?? const <String>[]).toSet();
  }

  Future<void> _save(Set<String> days) async {
    final prefs = await SharedPreferences.getInstance();
    final sorted = days.toList()..sort();
    await prefs.setStringList(_key, sorted);
  }

  /// Called on launch, on resume and whenever a section is finished. Looks at
  /// the two sections themselves rather than at a separate tick box, so the
  /// record cannot drift from what he actually read.
  Future<bool> refresh(List<Section> sections) async {
    Section? find(String needle) {
      for (final s in sections) {
        if (s.name.contains(needle)) return s;
      }
      return null;
    }

    final morning = find('صباح');
    final evening = find('مساء');
    if (morning == null || evening == null) return false;
    if (morning.azkar.isEmpty || evening.azkar.isEmpty) return false;

    final done = morning.overallProgress >= 1.0 && evening.overallProgress >= 1.0;
    if (!done) return false;

    final days = await _load();
    final today = _dateKey(DateTime.now());
    if (days.contains(today)) return false;
    days.add(today);
    await _save(days);
    return true;
  }

  /// Consecutive days that count, ending today (or yesterday, so the streak is
  /// still shown in the morning before today's wird is read).
  Future<int> streak() async {
    final days = await _load();
    var count = 0;
    var cursor = DateTime.now();
    if (!days.contains(_dateKey(cursor))) {
      cursor = cursor.subtract(const Duration(days: 1));
      if (!days.contains(_dateKey(cursor))) return 0;
    }
    while (days.contains(_dateKey(cursor))) {
      count++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return count;
  }

  /// The most recent missed day inside the last week, if any: what «الحقها»
  /// would put back.
  Future<DateTime?> missedDay() async {
    final days = await _load();
    final prefs = await SharedPreferences.getInstance();
    final caughtUp = (prefs.getStringList(_catchUpKey) ?? const <String>[]).toSet();
    for (var i = 1; i <= 7; i++) {
      final day = DateTime.now().subtract(Duration(days: i));
      final key = _dateKey(day);
      if (!days.contains(key) && !caughtUp.contains(key)) return day;
    }
    return null;
  }

  /// Marks a missed day as made up. It counts towards the streak from now on,
  /// and is remembered as a catch-up so the app never pretends it was on time.
  Future<void> catchUp(DateTime day) async {
    final days = await _load();
    days.add(_dateKey(day));
    await _save(days);
    final prefs = await SharedPreferences.getInstance();
    final caughtUp = (prefs.getStringList(_catchUpKey) ?? const <String>[]).toSet();
    caughtUp.add(_dateKey(day));
    await prefs.setStringList(_catchUpKey, caughtUp.toList()..sort());
  }

  /// The last seven days, oldest first, for the strip.
  Future<List<bool>> lastSeven() async {
    final days = await _load();
    final out = <bool>[];
    for (var i = 6; i >= 0; i--) {
      out.add(days.contains(_dateKey(DateTime.now().subtract(Duration(days: i)))));
    }
    return out;
  }

  /// One line telling him where he stands, for the top of the home screen.
  Future<String> statusLine(List<Section> sections) async {
    final s = await streak();
    Section? find(String needle) {
      for (final section in sections) {
        if (section.name.contains(needle)) return section;
      }
      return null;
    }

    final morning = find('صباح');
    final evening = find('مساء');
    final left = <int>[];
    for (final section in [morning, evening]) {
      if (section == null) continue;
      final remaining =
          section.azkar.where((z) => !z.isCompleted).length;
      if (remaining > 0) left.add(remaining);
    }

    if (left.isEmpty) {
      return s > 0 ? 'وردك خلص — $s يوم ورا بعض. اقفل هنا.' : 'وردك خلص النهاردة.';
    }
    final total = left.fold<int>(0, (a, b) => a + b);
    if (s > 0) {
      return 'فاضلك $total ذكر النهاردة، ووردك $s يوم ورا بعض.';
    }
    return 'فاضلك $total ذكر النهاردة.';
  }
}
