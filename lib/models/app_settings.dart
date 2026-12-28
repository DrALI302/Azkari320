import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';

enum AppThemeColor { green, blue, gold }

class AppSettings {
  final double fontSize;
  final FontWeight fontWeight;
  final TextAlign textAlign;
  final bool hideCompleted;
  final bool isDark;
  final AppThemeColor themeColor;

  /// The app's language, saved like every other setting.
  final AppLanguage language;
  final bool morningReminderEnabled;
  final int morningReminderHour;
  final int morningReminderMinute;
  final bool morningSoundEnabled;
  final bool eveningSoundEnabled;
  final bool salawatSoundEnabled;

  /// The salawat reminder is a cadence, not a single daily time: it repeats
  /// every [salawatIntervalMinutes] for [salawatRepeat] notifications.
  final int salawatIntervalMinutes;
  final int salawatRepeat;
  final bool salawatReminderEnabled;
  final int salawatReminderHour;
  final int salawatReminderMinute;
  final int salawatTarget;
  final bool eveningReminderEnabled;
  final int eveningReminderHour;
  final int eveningReminderMinute;
  /// 0 = off, 1 = light, 2 = medium, 3 = strong.
  final int vibrationLevel;
  final bool dailyResetEnabled;

  /// The tasbeeh that sits in the notification shade, so he can count from
  /// another app. On by default: it is the reason the counter gets used.
  final bool tasbeehBarEnabled;

  const AppSettings({
    this.fontSize = 18,
    this.fontWeight = FontWeight.w400,
    this.textAlign = TextAlign.right,
    this.hideCompleted = true,
    this.isDark = false,
    this.themeColor = AppThemeColor.green,
    this.language = AppLanguage.ar,
    this.morningReminderEnabled = false,
    this.morningReminderHour = 6,
    this.morningReminderMinute = 0,
    this.morningSoundEnabled = true,
    this.eveningSoundEnabled = true,
    this.salawatSoundEnabled = true,
    this.salawatIntervalMinutes = 60,
    this.salawatRepeat = 3,
    this.salawatReminderEnabled = false,
    this.salawatReminderHour = 20,
    this.salawatReminderMinute = 0,
    this.salawatTarget = 100,
    this.eveningReminderEnabled = false,
    this.eveningReminderHour = 17,
    this.eveningReminderMinute = 0,
    this.vibrationLevel = 1,
    this.dailyResetEnabled = true,
    this.tasbeehBarEnabled = true,
  });

  TimeOfDay get morningReminderTime =>
      TimeOfDay(hour: morningReminderHour, minute: morningReminderMinute);

  TimeOfDay get eveningReminderTime =>
      TimeOfDay(hour: eveningReminderHour, minute: eveningReminderMinute);

  AppSettings copyWith({
    double? fontSize,
    FontWeight? fontWeight,
    TextAlign? textAlign,
    bool? hideCompleted,
    bool? isDark,
    AppThemeColor? themeColor,
    AppLanguage? language,
    bool? morningSoundEnabled,
    bool? eveningSoundEnabled,
    bool? salawatSoundEnabled,
    int? salawatIntervalMinutes,
    int? salawatRepeat,
    bool? salawatReminderEnabled,
    int? salawatReminderHour,
    int? salawatReminderMinute,
    int? salawatTarget,
    bool? morningReminderEnabled,
    int? morningReminderHour,
    int? morningReminderMinute,
    bool? eveningReminderEnabled,
    int? eveningReminderHour,
    int? eveningReminderMinute,
    int? vibrationLevel,
    bool? dailyResetEnabled,
    bool? tasbeehBarEnabled,
  }) {
    return AppSettings(
      fontSize: fontSize ?? this.fontSize,
      fontWeight: fontWeight ?? this.fontWeight,
      textAlign: textAlign ?? this.textAlign,
      hideCompleted: hideCompleted ?? this.hideCompleted,
      isDark: isDark ?? this.isDark,
      themeColor: themeColor ?? this.themeColor,
      language: language ?? this.language,
      morningReminderEnabled:
          morningReminderEnabled ?? this.morningReminderEnabled,
      morningReminderHour: morningReminderHour ?? this.morningReminderHour,
      morningReminderMinute:
          morningReminderMinute ?? this.morningReminderMinute,
      eveningReminderEnabled:
          eveningReminderEnabled ?? this.eveningReminderEnabled,
      eveningReminderHour: eveningReminderHour ?? this.eveningReminderHour,
      eveningReminderMinute:
          eveningReminderMinute ?? this.eveningReminderMinute,
      morningSoundEnabled: morningSoundEnabled ?? this.morningSoundEnabled,
      eveningSoundEnabled: eveningSoundEnabled ?? this.eveningSoundEnabled,
      salawatSoundEnabled: salawatSoundEnabled ?? this.salawatSoundEnabled,
      salawatIntervalMinutes:
          salawatIntervalMinutes ?? this.salawatIntervalMinutes,
      salawatRepeat: salawatRepeat ?? this.salawatRepeat,
      salawatReminderEnabled:
          salawatReminderEnabled ?? this.salawatReminderEnabled,
      salawatReminderHour: salawatReminderHour ?? this.salawatReminderHour,
      salawatReminderMinute:
          salawatReminderMinute ?? this.salawatReminderMinute,
      salawatTarget: salawatTarget ?? this.salawatTarget,
      vibrationLevel: vibrationLevel ?? this.vibrationLevel,
      dailyResetEnabled: dailyResetEnabled ?? this.dailyResetEnabled,
      tasbeehBarEnabled: tasbeehBarEnabled ?? this.tasbeehBarEnabled,
    );
  }

  Map<String, dynamic> toJson() => {
        'fontSize': fontSize,
        'fontWeight': _weightToString(fontWeight),
        'textAlign': _alignToString(textAlign),
        'hideCompleted': hideCompleted,
        'isDark': isDark,
        'themeColor': themeColor.name,
        'language': language.name,
        'morningReminderEnabled': morningReminderEnabled,
        'morningReminderHour': morningReminderHour,
        'morningReminderMinute': morningReminderMinute,
        'morningSoundEnabled': morningSoundEnabled,
        'eveningSoundEnabled': eveningSoundEnabled,
        'salawatSoundEnabled': salawatSoundEnabled,
        'salawatIntervalMinutes': salawatIntervalMinutes,
        'salawatRepeat': salawatRepeat,
        'salawatReminderEnabled': salawatReminderEnabled,
        'salawatReminderHour': salawatReminderHour,
        'salawatReminderMinute': salawatReminderMinute,
        'salawatTarget': salawatTarget,
        'eveningReminderEnabled': eveningReminderEnabled,
        'eveningReminderHour': eveningReminderHour,
        'eveningReminderMinute': eveningReminderMinute,
        'vibrationLevel': vibrationLevel,
        'dailyResetEnabled': dailyResetEnabled,
        'tasbeehBarEnabled': tasbeehBarEnabled,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      fontSize: (json['fontSize'] as num?)?.toDouble() ?? 18,
      fontWeight: _weightFromString(json['fontWeight'] as String?),
      textAlign: _alignFromString(json['textAlign'] as String?),
      hideCompleted: json['hideCompleted'] as bool? ?? true,
      isDark: json['isDark'] as bool? ?? false,
      themeColor: _themeColorFromString(json['themeColor'] as String?),
      morningReminderEnabled:
          json['morningReminderEnabled'] as bool? ?? false,
      morningReminderHour:
          (json['morningReminderHour'] as num?)?.toInt() ?? 6,
      morningReminderMinute:
          (json['morningReminderMinute'] as num?)?.toInt() ?? 0,
      eveningReminderEnabled:
          json['eveningReminderEnabled'] as bool? ?? false,
      eveningReminderHour:
          (json['eveningReminderHour'] as num?)?.toInt() ?? 17,
      eveningReminderMinute:
          (json['eveningReminderMinute'] as num?)?.toInt() ?? 0,
      morningSoundEnabled: json['morningSoundEnabled'] as bool? ?? true,
      eveningSoundEnabled: json['eveningSoundEnabled'] as bool? ?? true,
      salawatSoundEnabled: json['salawatSoundEnabled'] as bool? ?? true,
      salawatIntervalMinutes:
          (json['salawatIntervalMinutes'] as num?)?.toInt() ?? 60,
      salawatRepeat: (json['salawatRepeat'] as num?)?.toInt() ?? 3,
      salawatReminderEnabled:
          json['salawatReminderEnabled'] as bool? ?? false,
      salawatReminderHour:
          (json['salawatReminderHour'] as num?)?.toInt() ?? 20,
      salawatReminderMinute:
          (json['salawatReminderMinute'] as num?)?.toInt() ?? 0,
      salawatTarget: (json['salawatTarget'] as num?)?.toInt() ?? 100,
      vibrationLevel: (json['vibrationLevel'] as num?)?.toInt() ?? 1,
      dailyResetEnabled: json['dailyResetEnabled'] as bool? ?? true,
      tasbeehBarEnabled: json['tasbeehBarEnabled'] as bool? ?? true,
    );
  }

  static String _alignToString(TextAlign align) {
    switch (align) {
      case TextAlign.left:
        return 'left';
      case TextAlign.center:
        return 'center';
      case TextAlign.right:
      default:
        return 'right';
    }
  }

  static TextAlign _alignFromString(String? value) {
    switch (value) {
      case 'left':
        return TextAlign.left;
      case 'center':
        return TextAlign.center;
      case 'right':
      default:
        return TextAlign.right;
    }
  }

  static String _weightToString(FontWeight weight) {
    if (weight == FontWeight.w400) return 'light';
    if (weight == FontWeight.w600) return 'medium';
    if (weight == FontWeight.w700) return 'bold';
    return 'regular';
  }

  static FontWeight _weightFromString(String? value) {
    switch (value) {
      case 'light':
        return FontWeight.w400;
      case 'medium':
        return FontWeight.w600;
      case 'bold':
        return FontWeight.w700;
      case 'regular':
      default:
        return FontWeight.w400;
    }
  }

  static AppThemeColor _themeColorFromString(String? value) {
    return AppThemeColor.values.firstWhere(
      (c) => c.name == value,
      orElse: () => AppThemeColor.green,
    );
  }
}
