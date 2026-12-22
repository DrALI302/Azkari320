import 'package:flutter_test/flutter_test.dart';
import 'package:azkari5/services/reminder_time.dart';

/// The acceptance gate for the reminders: a time the user picks must read back
/// as the same time, in the same 12-hour form, out of the same code the screen
/// uses. This is the test that replaces "ask him to try it again".
void main() {
  // A fixed "now": 22 December 2026, 10:58 local, which is the moment the
  // read-back was caught being two hours off on his phone.
  final now = DateTime(2026, 12, 22, 10, 58);

  test('a picked time reads back as the same wall clock', () {
    const picks = [
      [0, 5], // 12:05 ص
      [0, 0], // 12:00 ص
      [6, 0], // 6:00 ص
      [10, 59], // 10:59 ص — the one that failed
      [11, 59], // 11:59 ص
      [12, 0], // 12:00 م
      [12, 30], // 12:30 م
      [13, 5], // 1:05 م
      [17, 0], // 5:00 م
      [23, 59], // 11:59 م
    ];

    for (final pick in picks) {
      final hour = pick[0];
      final minute = pick[1];
      final armed = scheduleInstant(now, hour, minute);

      // The stored form the app writes and reads back.
      final stored = armed.toIso8601String();
      final readBack = DateTime.parse(stored);

      expect(
        formatTime12(readBack.hour, readBack.minute),
        formatTime12(hour, minute),
        reason: 'picked ${formatTime12(hour, minute)} and read back '
            '${formatTime12(readBack.hour, readBack.minute)}',
      );
      expect(readBack.hour, hour);
      expect(readBack.minute, minute);
    }
  });

  test('meridiem is right on the boundaries', () {
    expect(formatTime12(0, 5), '12:05 ص');
    expect(formatTime12(12, 0), '12:00 م');
    expect(formatTime12(12, 30), '12:30 م');
    expect(formatTime12(11, 59), '11:59 ص');
    expect(formatTime12(23, 59), '11:59 م');
  });

  test('a time already past today arms tomorrow at the same wall clock', () {
    final armed = nextOccurrence(now, 9, 0);
    expect(armed.day, 23);
    expect(armed.hour, 9);
    expect(armed.minute, 0);
    expect(describeArmed(armed, now), 'بكرة 9:00 ص');
  });

  test('a time still to come today arms today', () {
    final armed = nextOccurrence(now, 10, 59);
    expect(armed.day, 22);
    expect(armed.hour, 10);
    expect(armed.minute, 59);
    expect(describeArmed(armed, now), 'النهاردة 10:59 ص');
  });

  test('the armed instant is the local wall clock, never shifted', () {
    final armed = scheduleInstant(now, 10, 59);
    expect(armed.timeZoneOffset, now.timeZoneOffset);
    expect(armed.hour, 10);
    expect(armed.minute, 59);
  });

  test('nothing armed says so', () {
    expect(armedLine(null, now), 'التذكير الجاي: مش متسجل');
  });
}
