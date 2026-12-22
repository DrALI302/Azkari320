import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:azkari5/models/app_settings.dart';

/// The gate for the "the switch does not move" class of bug.
///
/// copyWith accepted every reminder field in its parameter list and then never
/// passed the new values into the constructor, so the result silently fell back
/// to the defaults: the salawat switch was built from a value that could never
/// become true, and the sound switches were built from a value that could never
/// become false. Tapping looked dead because it was dead.
///
/// This test fails if any field is dropped again.
void main() {
  test('copyWith actually changes every field it accepts', () {
    const before = AppSettings();

    final after = before.copyWith(
      fontSize: 22,
      fontWeight: FontWeight.w700,
      textAlign: TextAlign.center,
      hideCompleted: !before.hideCompleted,
      isDark: !before.isDark,
      themeColor: AppThemeColor.gold,
      morningReminderEnabled: !before.morningReminderEnabled,
      morningReminderHour: 5,
      morningReminderMinute: 45,
      morningSoundEnabled: !before.morningSoundEnabled,
      eveningReminderEnabled: !before.eveningReminderEnabled,
      eveningReminderHour: 18,
      eveningReminderMinute: 20,
      eveningSoundEnabled: !before.eveningSoundEnabled,
      salawatReminderEnabled: !before.salawatReminderEnabled,
      salawatReminderHour: 21,
      salawatReminderMinute: 15,
      salawatTarget: 250,
      salawatSoundEnabled: !before.salawatSoundEnabled,
      vibrationLevel: 3,
      dailyResetEnabled: !before.dailyResetEnabled,
    );

    expect(after.fontSize, 22);
    expect(after.fontWeight, FontWeight.w700);
    expect(after.textAlign, TextAlign.center);
    expect(after.hideCompleted, !before.hideCompleted);
    expect(after.isDark, !before.isDark);
    expect(after.themeColor, AppThemeColor.gold);

    expect(after.morningReminderEnabled, !before.morningReminderEnabled);
    expect(after.morningReminderHour, 5);
    expect(after.morningReminderMinute, 45);
    expect(after.morningSoundEnabled, !before.morningSoundEnabled);

    expect(after.eveningReminderEnabled, !before.eveningReminderEnabled);
    expect(after.eveningReminderHour, 18);
    expect(after.eveningReminderMinute, 20);
    expect(after.eveningSoundEnabled, !before.eveningSoundEnabled);

    expect(after.salawatReminderEnabled, !before.salawatReminderEnabled);
    expect(after.salawatReminderHour, 21);
    expect(after.salawatReminderMinute, 15);
    expect(after.salawatTarget, 250);
    expect(after.salawatSoundEnabled, !before.salawatSoundEnabled);

    expect(after.vibrationLevel, 3);
    expect(after.dailyResetEnabled, !before.dailyResetEnabled);
  });

  test('a switch turned on stays on, and off stays off, through save/load', () {
    // The exact two taps he reported: salawat on, sound off.
    var s = const AppSettings();
    s = s.copyWith(salawatReminderEnabled: true, salawatSoundEnabled: false);
    expect(s.salawatReminderEnabled, isTrue);
    expect(s.salawatSoundEnabled, isFalse);

    final roundTripped = AppSettings.fromJson(s.toJson());
    expect(roundTripped.salawatReminderEnabled, isTrue);
    expect(roundTripped.salawatSoundEnabled, isFalse);

    // And toggling back is symmetric.
    final back = roundTripped.copyWith(
      salawatReminderEnabled: false,
      salawatSoundEnabled: true,
    );
    expect(back.salawatReminderEnabled, isFalse);
    expect(back.salawatSoundEnabled, isTrue);
  });

  test('every field survives toJson and fromJson', () {
    // The second half of the same bug: fromJson read the reminder fields out of
    // the map and never passed them to the constructor either, so a switch that
    // did move came back off after a restart.
    final all = const AppSettings().copyWith(
      fontSize: 21,
      fontWeight: FontWeight.w600,
      textAlign: TextAlign.left,
      hideCompleted: false,
      isDark: false,
      themeColor: AppThemeColor.blue,
      morningReminderEnabled: true,
      morningReminderHour: 4,
      morningReminderMinute: 55,
      morningSoundEnabled: false,
      eveningReminderEnabled: true,
      eveningReminderHour: 19,
      eveningReminderMinute: 5,
      eveningSoundEnabled: false,
      salawatReminderEnabled: true,
      salawatReminderHour: 22,
      salawatReminderMinute: 40,
      salawatTarget: 1000,
      salawatSoundEnabled: false,
      vibrationLevel: 0,
      dailyResetEnabled: false,
    );

    expect(AppSettings.fromJson(all.toJson()).toJson(), all.toJson());
  });

  test('copyWith leaves untouched fields alone', () {
    const before = AppSettings(
      salawatReminderEnabled: true,
      salawatTarget: 33,
      morningSoundEnabled: false,
    );
    final after = before.copyWith(vibrationLevel: 2);
    expect(after.salawatReminderEnabled, isTrue);
    expect(after.salawatTarget, 33);
    expect(after.morningSoundEnabled, isFalse);
    expect(after.vibrationLevel, 2);
  });
}
