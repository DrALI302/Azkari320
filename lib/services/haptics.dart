import 'package:flutter/services.dart';

/// Central place for tap vibration so the user can control its strength
/// (or turn it off) from settings. [level]: 0 off, 1 light, 2 medium, 3 strong.
class Haptics {
  Haptics._();
  static int level = 1;

  /// Vibration for a normal counter tap.
  static void tap() {
    switch (level) {
      case 1:
        HapticFeedback.lightImpact();
      case 2:
        HapticFeedback.mediumImpact();
      case 3:
        HapticFeedback.heavyImpact();
    }
  }

  /// Slightly stronger feedback (long-press, completion).
  static void strong() {
    switch (level) {
      case 1:
        HapticFeedback.mediumImpact();
      case 2:
      case 3:
        HapticFeedback.heavyImpact();
    }
  }
}
