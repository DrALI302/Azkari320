/// The reminder's time maths, kept pure and separate so a test can take a wall
/// clock time through the exact arm-and-read-back path the screen uses.
///
/// The rule this file exists to guarantee: a time the user picks is the time
/// the app shows back. No zone conversion happens here at all - everything is
/// the device's own local wall clock, which is what the picker hands over.
library;

import '../l10n/app_strings.dart';

/// The next occurrence of [hour]:[minute] strictly after [now], in local time.
DateTime nextOccurrence(DateTime now, int hour, int minute) {
  final candidate = DateTime(now.year, now.month, now.day, hour, minute);
  if (candidate.isAfter(now)) return candidate;
  return DateTime(now.year, now.month, now.day, hour, minute)
      .add(const Duration(days: 1));
}

/// 12-hour clock with an Arabic meridiem, the same shape the picker shows:
/// 10:59 ص, 12:00 م, 12:30 ص, 11:59 م.
String formatTime12(int hour, int minute) {
  final h = hour % 12 == 0 ? 12 : hour % 12;
  final suffix = hour < 12 ? (L.isArabic ? 'ص' : 'AM') : (L.isArabic ? 'م' : 'PM');
  return '$h:${minute.toString().padLeft(2, '0')} $suffix';
}

/// «النهاردة 10:59 ص» / «بكرة 12:00 م» for an armed reminder.
String describeArmed(DateTime armed, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(armed.year, armed.month, armed.day);
  final label = day == today ? L.pick('النهاردة', "today") : L.pick('بكرة', "tomorrow");
  return '$label ${formatTime12(armed.hour, armed.minute)}';
}

/// The line the reminders screen shows. [armed] is what the app stored when it
/// armed the alarm; when nothing is stored it says so instead of guessing.
String armedLine(DateTime? armed, DateTime now, {String? which}) {
  if (armed == null) return L.pick('التذكير الجاي: مش متسجل', "Next reminder: not registered");
  final suffix = which == null ? '' : ' ($which)';
  return L.pick('التذكير الجاي: ${describeArmed(armed, now)}$suffix', "Next reminder: ${describeArmed(armed, now)}$suffix");
}

/// The instant to hand to the scheduler for [hour]:[minute]: the same wall
/// clock, converted once, by Dart, using the device's own zone.
DateTime scheduleInstant(DateTime now, int hour, int minute) =>
    nextOccurrence(now, hour, minute);
