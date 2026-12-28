import 'package:flutter_test/flutter_test.dart';
import 'package:azkari5/services/prayer_service.dart';

/// The same gate as the app settings: a field that is accepted by copyWith or
/// read by fromJson and then dropped before it reaches the object comes back as
/// a default, and the switch it drives looks dead. PrayerSettings carries the
/// adhan switches, the per-prayer sounds and the new approach-time reminders,
/// so it gets the same test.
void main() {
  test('copyWith changes every field it accepts', () {
    const before = PrayerSettings();
    final after = before.copyWith(
      cityName: 'بني سويف',
      latitude: 29.0661,
      longitude: 31.0994,
      method: 'umm_al_qura',
      hanafi: true,
      hijriOffset: 1,
      showAfterSplash: false,
      manualTimes: const {'fajr': '04:30'},
      iqamaMinutes: const {'fajr': 20},
      adhanEnabled: const {'fajr': false},
      adhanSound: const {'fajr': 'islam'},
      adhanCustomFile: const {'fajr': '/tmp/a.mp3'},
      adhanFullScreen: false,
      adhanVolume: 0.5,
      approachEnabled: true,
      approachOn: const {'fajr': false},
      approachMinutes: const {'fajr': 25},
    );

    expect(after.cityName, 'بني سويف');
    expect(after.latitude, 29.0661);
    expect(after.longitude, 31.0994);
    expect(after.method, 'umm_al_qura');
    expect(after.hanafi, isTrue);
    expect(after.hijriOffset, 1);
    expect(after.showAfterSplash, isFalse);
    expect(after.manualTimes['fajr'], '04:30');
    expect(after.iqamaMinutesFor(PrayerKey.fajr), 20);
    expect(after.adhanFor(PrayerKey.fajr), isFalse);
    expect(after.soundFor(PrayerKey.fajr), 'islam');
    expect(after.customFileFor(PrayerKey.fajr), '/tmp/a.mp3');
    expect(after.adhanFullScreen, isFalse);
    expect(after.adhanVolume, 0.5);
    expect(after.approachEnabled, isTrue);
    expect(after.approachFor(PrayerKey.fajr), isFalse);
    expect(after.approachMinutesFor(PrayerKey.fajr), 25);
  });

  test('every field survives toJson and fromJson', () {
    final all = const PrayerSettings().copyWith(
      cityName: 'أسوان',
      latitude: 24.0889,
      longitude: 32.8998,
      method: 'karachi',
      hanafi: true,
      hijriOffset: -1,
      showAfterSplash: false,
      manualTimes: const {'asr': '15:40'},
      iqamaMinutes: const {'asr': 10},
      adhanEnabled: const {'asr': false, 'isha': true},
      adhanSound: const {'asr': 'qatami'},
      adhanCustomFile: const {'asr': '/tmp/b.mp3'},
      adhanFullScreen: false,
      adhanVolume: 0.35,
      approachEnabled: true,
      approachOn: const {'asr': false},
      approachMinutes: const {'asr': 40},
    );

    expect(PrayerSettings.fromJson(all.toJson()).toJson(), all.toJson());
  });

  // The day runs as one chain: the warning before the adhan, the adhan, the
  // iqama, then the post-prayer adhkar. The warning is therefore on by default
  // now, ten minutes before, and sunrise is included.
  test('approach reminders are on by default, ten minutes, and sunrise is allowed', () {
    const defaults = PrayerSettings();
    expect(defaults.approachFor(PrayerKey.fajr), isTrue);
    expect(defaults.approachFor(PrayerKey.sunrise), isTrue);
    expect(defaults.approachMinutesFor(PrayerKey.isha), 10);

    final off = defaults.copyWith(approachEnabled: false);
    expect(off.approachFor(PrayerKey.fajr), isFalse);

    final on = defaults.copyWith(approachEnabled: true);
    expect(on.approachFor(PrayerKey.fajr), isTrue);
    expect(on.approachFor(PrayerKey.sunrise), isTrue);
    expect(on.approachMinutesFor(PrayerKey.isha), 10);

    final silenced = on.copyWith(approachOn: const {'fajr': false});
    expect(silenced.approachFor(PrayerKey.fajr), isFalse);
    expect(silenced.approachFor(PrayerKey.dhuhr), isTrue);

    final custom = on.copyWith(approachMinutes: const {'isha': 20});
    expect(custom.approachMinutesFor(PrayerKey.isha), 20);
  });
}
