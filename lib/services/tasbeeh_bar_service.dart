import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The tasbeeh that lives in the notification shade.
///
/// The buttons are native, so they keep counting with the app closed; the count
/// itself lives in the same preferences entry the counter screen uses. The app
/// therefore has to reload that entry when it comes back to the foreground, or
/// it would show a number from before the last tap in the shade.
class TasbeehBarService {
  TasbeehBarService._();

  static const MethodChannel _channel = MethodChannel('azkari/widget');
  static const String _prefKey = 'tasbeeh_bar_on';

  /// Remembers the choice and puts the bar up (or takes it down) now.
  static Future<void> apply(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKey, enabled);
    try {
      await _channel.invokeMethod<void>(
        enabled ? 'showTasbeehBar' : 'hideTasbeehBar',
      );
    } catch (_) {
      // Nothing to do: the switch is saved and the next launch applies it.
    }
  }

  /// Called on launch and on every resume, so a bar he turned off never comes
  /// back and one he turned on appears without opening settings again.
  static Future<void> syncFromSettings(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKey, enabled);
    try {
      await _channel.invokeMethod<void>(
        enabled ? 'showTasbeehBar' : 'hideTasbeehBar',
      );
    } catch (_) {}
  }

  /// Redraws the bar after a tap inside the app, so both show the same number.
  static Future<void> refresh() async {
    try {
      await _channel.invokeMethod<void>('refreshTasbeehBar');
    } catch (_) {}
  }
}
