import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import 'prayer_service.dart';

/// Which part of his day he is in, and therefore which adhkar belong to it.
enum DayMoment { morning, postPrayer, evening, sleep, idle }

/// The moment, with the words the app uses to offer it.
class DayMomentInfo {
  final DayMoment moment;

  /// A fragment of the section's name to open: صباح، مساء، نوم.
  final String sectionNeedle;

  /// True when the thing to open is the post-prayer adhkar screen rather than
  /// one of his own sections.
  final bool postPrayer;

  final String title;
  final String subtitle;
  final String action;
  final IconData icon;

  const DayMomentInfo({
    required this.moment,
    required this.sectionNeedle,
    required this.postPrayer,
    required this.title,
    required this.subtitle,
    required this.action,
    required this.icon,
  });
}

/// Turns the prayer times into the app's sense of "now".
///
/// The windows are deliberately generous: the morning adhkar stay on offer
/// until a third of the day has gone, the evening ones from Asr, and the sleep
/// ones from Isha until the small hours. Outside those windows nothing is
/// pushed, because an app that always has a task for you is an app you close.
class DayContext {
  DayContext._();

  static DayMomentInfo now(PrayerSettings s, {DateTime? at}) {
    final t = at ?? DateTime.now();
    final times = PrayerService.instance.timesFor(t, s);
    DateTime timeOf(PrayerKey key) =>
        times.firstWhere((e) => e.key == key).time;

    final fajr = timeOf(PrayerKey.fajr);
    final dhuhr = timeOf(PrayerKey.dhuhr);
    final asr = timeOf(PrayerKey.asr);
    final maghrib = timeOf(PrayerKey.maghrib);
    final isha = timeOf(PrayerKey.isha);

    // The post-prayer window comes first: it is short, and it is the one thing
    // that is only right now.
    for (final key in [
      PrayerKey.fajr,
      PrayerKey.dhuhr,
      PrayerKey.asr,
      PrayerKey.maghrib,
      PrayerKey.isha,
    ]) {
      final start = timeOf(key);
      final end = start.add(const Duration(minutes: 45));
      if (!t.isBefore(start) && t.isBefore(end)) {
        return DayMomentInfo(
          moment: DayMoment.postPrayer,
          sectionNeedle: '',
          postPrayer: true,
          title: L.pick('أذكار بعد صلاة ${kPrayerNames[key]}', 'The adhkar after ${kPrayerNames[key]}'),
          subtitle: L.pick('دقايق وتخلص', 'A few minutes'),
          action: L.pick('ابدأ', 'Start'),
          icon: Icons.auto_stories_rounded,
        );
      }
    }

    final lateNight = t.hour < 3;
    if (lateNight || (!t.isBefore(isha) && t.hour >= 20)) {
      return DayMomentInfo(
        moment: DayMoment.sleep,
        sectionNeedle: 'نوم',
        postPrayer: false,
        title: L.pick('أذكار النوم', 'The adhkar before sleep'),
        subtitle: L.pick('اقفل يومك عليها', 'End the day with them'),
        action: L.pick('ابدأ', 'Start'),
        icon: Icons.bedtime_rounded,
      );
    }

    // Morning: from Fajr until about a third of the way to Dhuhr.
    final morningEnd = fajr.add(
      Duration(minutes: (dhuhr.difference(fajr).inMinutes / 3).round()),
    );
    if (!t.isBefore(fajr) && t.isBefore(morningEnd)) {
      return DayMomentInfo(
        moment: DayMoment.morning,
        sectionNeedle: 'صباح',
        postPrayer: false,
        title: L.pick('أذكار الصباح', 'The morning adhkar'),
        subtitle: L.pick('وقتها دلوقتي', 'This is their time'),
        action: L.pick('ابدأ', 'Start'),
        icon: Icons.wb_sunny_rounded,
      );
    }

    if (!t.isBefore(asr) && t.isBefore(maghrib)) {
      return DayMomentInfo(
        moment: DayMoment.evening,
        sectionNeedle: 'مساء',
        postPrayer: false,
        title: L.pick('أذكار المساء', 'The evening adhkar'),
        subtitle: L.pick('وقتها دلوقتي', 'This is their time'),
        action: L.pick('ابدأ', 'Start'),
        icon: Icons.nights_stay_rounded,
      );
    }

    return const DayMomentInfo(
      moment: DayMoment.idle,
      sectionNeedle: '',
      postPrayer: false,
      title: '',
      subtitle: '',
      action: '',
      icon: Icons.circle_outlined,
    );
  }
}
