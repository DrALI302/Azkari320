import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// A khatma: reading the whole Qur'an over a chosen number of days, with the
/// juz he has finished kept so the plan survives closing the app.
class KhatmaPlan {
  final DateTime start;
  final int days;
  final Set<int> doneJuz;
  final Set<String> readDays;

  const KhatmaPlan({
    required this.start,
    required this.days,
    required this.doneJuz,
    required this.readDays,
  });

  /// How many juz a day the plan asks for; a 30-day khatma is one a day.
  int get perDay => (30 / days).ceil();

  int get done => doneJuz.length;

  double get progress => done / 30;

  /// The next juz to read: the lowest not yet finished.
  List<int> get nextJuz {
    final out = <int>[];
    for (var i = 1; i <= 30 && out.length < perDay; i++) {
      if (!doneJuz.contains(i)) out.add(i);
    }
    return out;
  }

  /// Which day of the plan he is on, counting from the first day.
  int get dayNumber {
    final today = DateTime.now();
    final d = DateTime(today.year, today.month, today.day)
        .difference(DateTime(start.year, start.month, start.day))
        .inDays;
    return (d + 1).clamp(1, days);
  }

  /// The juz the plan says he should have finished by the end of today.
  int get expectedByNow => (perDay * dayNumber).clamp(0, 30);

  bool get behind => done < expectedByNow;

  KhatmaPlan copyWith({
    DateTime? start,
    int? days,
    Set<int>? doneJuz,
    Set<String>? readDays,
  }) =>
      KhatmaPlan(
        start: start ?? this.start,
        days: days ?? this.days,
        doneJuz: doneJuz ?? this.doneJuz,
        readDays: readDays ?? this.readDays,
      );

  Map<String, dynamic> toJson() => {
        'start': start.toIso8601String(),
        'days': days,
        'doneJuz': doneJuz.toList()..sort(),
        'readDays': readDays.toList()..sort(),
      };

  factory KhatmaPlan.fromJson(Map<String, dynamic> j) => KhatmaPlan(
        start: DateTime.tryParse(j['start'] as String? ?? '') ?? DateTime.now(),
        days: (j['days'] as num?)?.toInt() ?? 30,
        doneJuz: ((j['doneJuz'] as List?) ?? const [])
            .map((e) => (e as num).toInt())
            .toSet(),
        readDays: ((j['readDays'] as List?) ?? const [])
            .map((e) => e.toString())
            .toSet(),
      );
}

class KhatmaService {
  KhatmaService._();
  static final KhatmaService instance = KhatmaService._();

  static const _key = 'khatma_plan_v1';

  String _dateKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  Future<KhatmaPlan?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return null;
    try {
      return KhatmaPlan.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> _save(KhatmaPlan plan) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(plan.toJson()));
  }

  Future<KhatmaPlan> start(int days) async {
    final plan = KhatmaPlan(
      start: DateTime.now(),
      days: days,
      doneJuz: <int>{},
      readDays: <String>{},
    );
    await _save(plan);
    return plan;
  }

  Future<KhatmaPlan> markJuz(KhatmaPlan plan, int juz) async {
    final done = Set<int>.from(plan.doneJuz);
    if (!done.remove(juz)) done.add(juz);
    final days = Set<String>.from(plan.readDays);
    if (done.length > plan.doneJuz.length) days.add(_dateKey(DateTime.now()));
    final next = plan.copyWith(doneJuz: done, readDays: days);
    await _save(next);
    return next;
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }

  /// Consecutive days with at least one juz read.
  Future<int> streak(KhatmaPlan plan) async {
    var count = 0;
    var cursor = DateTime.now();
    if (!plan.readDays.contains(_dateKey(cursor))) {
      cursor = cursor.subtract(const Duration(days: 1));
      if (!plan.readDays.contains(_dateKey(cursor))) return 0;
    }
    while (plan.readDays.contains(_dateKey(cursor))) {
      count++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return count;
  }
}
