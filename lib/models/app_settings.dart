import 'package:flutter/material.dart';

class AppSettings {
  final double fontSize;
  final TextAlign textAlign;
  final bool hideCompleted;
  final bool isDark;

  const AppSettings({
    this.fontSize = 18,
    this.textAlign = TextAlign.right,
    this.hideCompleted = true,
    this.isDark = true,
  });

  AppSettings copyWith({
    double? fontSize,
    TextAlign? textAlign,
    bool? hideCompleted,
    bool? isDark,
  }) {
    return AppSettings(
      fontSize: fontSize ?? this.fontSize,
      textAlign: textAlign ?? this.textAlign,
      hideCompleted: hideCompleted ?? this.hideCompleted,
      isDark: isDark ?? this.isDark,
    );
  }

  Map<String, dynamic> toJson() => {
        'fontSize': fontSize,
        'textAlign': _alignToString(textAlign),
        'hideCompleted': hideCompleted,
        'isDark': isDark,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      fontSize: (json['fontSize'] as num?)?.toDouble() ?? 18,
      textAlign: _alignFromString(json['textAlign'] as String?),
      hideCompleted: json['hideCompleted'] as bool? ?? true,
      isDark: json['isDark'] as bool? ?? true,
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
}
