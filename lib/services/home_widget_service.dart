import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/daily_dhikr.dart';
import 'prayer_service.dart';

/// Keeps the home-screen widget's facts up to date.
///
/// The widget itself is native Android (it has to draw when the app is closed),
/// so everything it shows is computed here — prayer maths lives in Dart — and
/// written to the app's own preferences, which the widget reads. The widget
/// then only counts and displays, which is why a tap on it works with the app
/// not running.
class HomeWidgetService {
  HomeWidgetService._();

  static const MethodChannel _channel = MethodChannel('azkari/widget');

  /// Rewrites the widget's facts and asks Android to redraw it.
  static Future<void> refresh({int wirdStreak = 0}) async {
    try {
      final settings = await PrayerService.instance.load();
      final now = DateTime.now();
      final next = PrayerService.instance.nextPrayer(now, settings);
      final prefs = await SharedPreferences.getInstance();

      await prefs.setString('widget_prayer_name', next.name);
      await prefs.setInt(
        'widget_prayer_time',
        next.time.millisecondsSinceEpoch,
      );
      await prefs.setString('widget_prayer_clock', formatClock(next.time));
      await prefs.setString(
        'widget_hijri',
        HijriDate.fromGregorian(now, offset: settings.hijriOffset).format(),
      );
      await prefs.setString('widget_weekday', weekdayName(now));
      await prefs.setString('widget_dhikr', DailyDhikr.today(now: now));
      await prefs.setInt('widget_wird_streak', wirdStreak);
      await prefs.setInt('widget_updated_at', now.millisecondsSinceEpoch);

      await _channel.invokeMethod<void>('updateWidgets');
    } catch (_) {
      // A widget that cannot refresh is not a reason to fail the app.
    }
  }

  /// The route a widget or bar tap asked for, once, then forgotten.
  static Future<String?> consumeRoute() async {
    try {
      return await _channel.invokeMethod<String>('consumeRoute');
    } catch (_) {
      return null;
    }
  }
}
