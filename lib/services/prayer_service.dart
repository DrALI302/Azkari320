import 'dart:convert';

import 'package:adhan/adhan.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_strings.dart';

class CityPreset {
  final String name;

  /// The governorate the town belongs to, shown next to the name so a town is
  /// never mistaken for another of the same name. Empty when unknown.
  final String gov;
  final double lat;
  final double lng;
  const CityPreset(this.name, this.gov, this.lat, this.lng);

  String get label => gov.isEmpty ? name : '$name - $gov';
}

/// Egyptian cities, the towns of المنيا first because that is where he lives,
/// then the rest of the governorates, then the two Hijazi cities.
///
/// Coordinates are the town centres from OpenStreetMap (Nominatim), read one
/// town at a time rather than typed from memory, because a wrong coordinate is
/// a wrong prayer time.
const List<CityPreset> kCityPresets = [
  // المنيا
  CityPreset('ملوي', 'المنيا', 27.7319, 30.8411),
  CityPreset('المنيا', 'المنيا', 28.1099, 30.7503),
  CityPreset('بني مزار', 'المنيا', 28.4962, 30.8029),
  CityPreset('سمالوط', 'المنيا', 28.3110, 30.7104),
  CityPreset('مغاغة', 'المنيا', 28.6462, 30.8408),
  CityPreset('مطاي', 'المنيا', 28.4177, 30.7862),
  CityPreset('أبو قرقاص', 'المنيا', 27.9306, 30.8377),
  CityPreset('دير مواس', 'المنيا', 27.6418, 30.8518),
  // باقي المحافظات
  CityPreset('القاهرة', 'القاهرة', 30.0444, 31.2357),
  CityPreset('الجيزة', 'الجيزة', 30.0131, 31.2089),
  CityPreset('الإسكندرية', 'الإسكندرية', 31.2001, 29.9187),
  CityPreset('بورسعيد', 'بورسعيد', 31.2632, 32.3055),
  CityPreset('السويس', 'السويس', 29.9745, 32.5371),
  CityPreset('الإسماعيلية', 'الإسماعيلية', 30.6044, 32.2771),
  CityPreset('المنصورة', 'الدقهلية', 31.0376, 31.3865),
  CityPreset('طنطا', 'الغربية', 30.7834, 30.9983),
  CityPreset('الزقازيق', 'الشرقية', 30.5853, 31.5035),
  CityPreset('دمنهور', 'البحيرة', 31.0375, 30.4711),
  CityPreset('كفر الشيخ', 'كفر الشيخ', 31.3815, 30.8514),
  CityPreset('بنها', 'القليوبية', 30.4625, 31.1841),
  CityPreset('شبين الكوم', 'المنوفية', 30.5545, 31.0098),
  CityPreset('دمياط', 'دمياط', 31.4167, 31.8214),
  CityPreset('بني سويف', 'بني سويف', 29.0661, 31.0994),
  CityPreset('الفيوم', 'الفيوم', 29.3084, 30.8428),
  CityPreset('أسيوط', 'أسيوط', 27.1809, 31.1837),
  CityPreset('سوهاج', 'سوهاج', 26.5591, 31.6948),
  CityPreset('قنا', 'قنا', 26.2408, 32.9084),
  CityPreset('الأقصر', 'الأقصر', 25.6872, 32.6396),
  CityPreset('أسوان', 'أسوان', 24.0889, 32.8998),
  CityPreset('الغردقة', 'البحر الأحمر', 27.2226, 33.8307),
  CityPreset('شرم الشيخ', 'جنوب سيناء', 27.8644, 34.2954),
  CityPreset('الطور', 'جنوب سيناء', 28.2417, 33.6236),
  CityPreset('العريش', 'شمال سيناء', 31.1236, 33.7984),
  CityPreset('مرسى مطروح', 'مطروح', 31.3529, 27.2395),
  CityPreset('الخارجة', 'الوادي الجديد', 25.4523, 30.5416),
  CityPreset('مكة المكرمة', 'السعودية', 21.3891, 39.8579),
  CityPreset('المدينة المنورة', 'السعودية', 24.5247, 39.5692),
];

const Map<String, String> kCalcMethods = {
  'egyptian': 'الهيئة المصرية العامة للمساحة',
  'umm_al_qura': 'أم القرى (مكة)',
  'muslim_world_league': 'رابطة العالم الإسلامي',
  'karachi': 'جامعة العلوم الإسلامية - كراتشي',
};

enum PrayerKey { fajr, sunrise, dhuhr, asr, maghrib, isha }

const Map<PrayerKey, String> kPrayerNames = {
  PrayerKey.fajr: 'الفجر',
  PrayerKey.sunrise: 'الشروق',
  PrayerKey.dhuhr: 'الظهر',
  PrayerKey.asr: 'العصر',
  PrayerKey.maghrib: 'المغرب',
  PrayerKey.isha: 'العشاء',
};

class PrayerEntry {
  final PrayerKey key;
  final DateTime time;
  final bool isManual;
  const PrayerEntry(this.key, this.time, this.isManual);

  /// Sunrise is shown in the list but is not a prayer to count down to.
  bool get isPrayer => key != PrayerKey.sunrise;
  String get name => kPrayerNames[key]!;
}

class PrayerSettings {
  final String cityName;

  /// The governorate shown beside the city name. Empty for a custom location.
  final String cityGovernorate;
  final double latitude;
  final double longitude;
  final String method;
  final bool hanafi;
  final int hijriOffset;
  final bool showAfterSplash;

  /// Manual overrides, keyed by [PrayerKey.name], value "HH:mm".
  final Map<String, String> manualTimes;

  /// Minutes added to the adhan for the iqama, keyed by [PrayerKey.name].
  /// Missing keys fall back to [defaultIqamaMinutes].
  final Map<String, int> iqamaMinutes;

  /// 15 minutes is the usual Egyptian mosque practice and his choice.
  static const int defaultIqamaMinutes = 15;

  /// Per-prayer adhan notifications. Missing keys mean on; sunrise is never an
  /// adhan.
  final Map<String, bool> adhanEnabled;

  bool adhanFor(PrayerKey key) =>
      key != PrayerKey.sunrise && (adhanEnabled[key.name] ?? true);

  /// Per-prayer sound: 'cc0', 'ccsa', 'default', 'silent', 'custom', or one of
  /// his own recordings ('islam', 'qatami', 'jazi', 'omar') in the personal
  /// build. Default is the
  /// CC0 recording, the one that carries no licence conditions.
  final Map<String, String> adhanSound;

  /// A file the user picked from his own device for a given prayer, copied
  /// into the app's private storage. Empty means the built-in recordings.
  final Map<String, String> adhanCustomFile;

  String? customFileFor(PrayerKey key) {
    final path = adhanCustomFile[key.name];
    return (path == null || path.isEmpty) ? null : path;
  }

  /// Approach-time reminders: a notice a few minutes before the adhan, with
  /// its own switch and its own number of minutes for each prayer.
  final bool approachEnabled;
  final Map<String, bool> approachOn;
  final Map<String, int> approachMinutes;

  static const int defaultApproachMinutes = 15;

  /// Sunrise is included on purpose: «قبل شروق الشمس» is one of the rows he
  /// pointed at, and a notice before sunrise is useful even though sunrise
  /// itself is not a prayer.
  bool approachFor(PrayerKey key) =>
      approachEnabled && (approachOn[key.name] ?? true);

  int approachMinutesFor(PrayerKey key) =>
      approachMinutes[key.name] ?? defaultApproachMinutes;

  /// The full-screen adhan screen with its own volume.
  final bool adhanFullScreen;
  final double adhanVolume;

  String soundFor(PrayerKey key) => adhanSound[key.name] ?? 'cc0';

  /// His town. This repository builds his own APK, so the app opens on ملوي
  /// and its governorate; a build made for anyone else passes
  /// `--dart-define=AZKARI_CITY=القاهرة` (or any name from [kCityPresets]) and
  /// gets that city instead. Nothing here is guessed at run time: the values
  /// come from the same [kCityPresets] entry the picker uses.
  static const _defaultCityName =
      String.fromEnvironment('AZKARI_CITY', defaultValue: 'ملوي');

  static CityPreset get _defaultCity {
    for (final c in kCityPresets) {
      if (c.name == _defaultCityName) return c;
    }
    return kCityPresets.first;
  }

  PrayerSettings.defaults()
      : cityName = _defaultCity.name,
        cityGovernorate = _defaultCity.gov,
        latitude = _defaultCity.lat,
        longitude = _defaultCity.lng,
        method = 'egyptian',
        hanafi = false,
        hijriOffset = 0,
        showAfterSplash = true,
        manualTimes = const {},
        iqamaMinutes = const {},
        adhanEnabled = const {},
        adhanSound = const {},
        adhanCustomFile = const {},
        adhanFullScreen = true,
        adhanVolume = 0.9,
        approachEnabled = false,
        approachOn = const {},
        approachMinutes = const {};

  const PrayerSettings({
    this.cityName = 'ملوي',
    this.cityGovernorate = 'المنيا',
    this.latitude = 27.7319,
    this.longitude = 30.8411,
    this.method = 'egyptian',
    this.hanafi = false,
    this.hijriOffset = 0,
    this.showAfterSplash = true,
    this.manualTimes = const {},
    this.iqamaMinutes = const {},
    this.adhanEnabled = const {},
    this.adhanSound = const {},
    this.adhanCustomFile = const {},
    this.adhanFullScreen = true,
    this.adhanVolume = 0.9,
    this.approachEnabled = false,
    this.approachOn = const {},
    this.approachMinutes = const {},
  });

  /// Iqama delay for [key] in minutes (sunrise has none).
  int iqamaMinutesFor(PrayerKey key) =>
      iqamaMinutes[key.name] ?? defaultIqamaMinutes;

  PrayerSettings copyWith({
    String? cityName,
    String? cityGovernorate,
    double? latitude,
    double? longitude,
    String? method,
    bool? hanafi,
    int? hijriOffset,
    bool? showAfterSplash,
    Map<String, String>? manualTimes,
    Map<String, int>? iqamaMinutes,
    Map<String, bool>? adhanEnabled,
    Map<String, String>? adhanSound,
    Map<String, String>? adhanCustomFile,
    bool? adhanFullScreen,
    double? adhanVolume,
    bool? approachEnabled,
    Map<String, bool>? approachOn,
    Map<String, int>? approachMinutes,
  }) {
    return PrayerSettings(
      cityName: cityName ?? this.cityName,
      cityGovernorate: cityGovernorate ?? this.cityGovernorate,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      method: method ?? this.method,
      hanafi: hanafi ?? this.hanafi,
      hijriOffset: hijriOffset ?? this.hijriOffset,
      showAfterSplash: showAfterSplash ?? this.showAfterSplash,
      manualTimes: manualTimes ?? this.manualTimes,
      iqamaMinutes: iqamaMinutes ?? this.iqamaMinutes,
      adhanEnabled: adhanEnabled ?? this.adhanEnabled,
      adhanSound: adhanSound ?? this.adhanSound,
      adhanCustomFile: adhanCustomFile ?? this.adhanCustomFile,
      adhanFullScreen: adhanFullScreen ?? this.adhanFullScreen,
      adhanVolume: adhanVolume ?? this.adhanVolume,
      approachEnabled: approachEnabled ?? this.approachEnabled,
      approachOn: approachOn ?? this.approachOn,
      approachMinutes: approachMinutes ?? this.approachMinutes,
    );
  }

  Map<String, dynamic> toJson() => {
        'cityName': cityName,
        'cityGovernorate': cityGovernorate,
        'latitude': latitude,
        'longitude': longitude,
        'method': method,
        'hanafi': hanafi,
        'hijriOffset': hijriOffset,
        'showAfterSplash': showAfterSplash,
        'manualTimes': manualTimes,
        'iqamaMinutes': iqamaMinutes,
        'adhanEnabled': adhanEnabled,
        'adhanSound': adhanSound,
        'adhanCustomFile': adhanCustomFile,
        'adhanFullScreen': adhanFullScreen,
        'adhanVolume': adhanVolume,
        'approachEnabled': approachEnabled,
        'approachOn': approachOn,
        'approachMinutes': approachMinutes,
      };

  factory PrayerSettings.fromJson(Map<String, dynamic> j) {
    const d = PrayerSettings();
    final cityName = j['cityName'] as String? ?? d.cityName;
    // Settings saved before the governorate existed: take it from the city
    // list rather than pairing his town with Cairo's governorate.
    var gov = j['cityGovernorate'] as String? ?? '';
    if (j['cityGovernorate'] == null) {
      for (final c in kCityPresets) {
        if (c.name == cityName) {
          gov = c.gov;
          break;
        }
      }
    }
    return PrayerSettings(
      cityName: cityName,
      cityGovernorate: gov,
      latitude: (j['latitude'] as num?)?.toDouble() ?? d.latitude,
      longitude: (j['longitude'] as num?)?.toDouble() ?? d.longitude,
      method: j['method'] as String? ?? d.method,
      hanafi: j['hanafi'] as bool? ?? false,
      hijriOffset: (j['hijriOffset'] as num?)?.toInt() ?? 0,
      showAfterSplash: j['showAfterSplash'] as bool? ?? true,
      manualTimes: (j['manualTimes'] as Map?)
              ?.map((k, v) => MapEntry(k.toString(), v.toString())) ??
          const {},
      adhanSound: (j['adhanSound'] as Map?)
              ?.map((k, v) => MapEntry(k.toString(), v.toString())) ??
          const {},
      adhanCustomFile: (j['adhanCustomFile'] as Map?)
              ?.map((k, v) => MapEntry(k.toString(), v.toString())) ??
          const {},
      adhanFullScreen: j['adhanFullScreen'] as bool? ?? true,
      adhanVolume: (j['adhanVolume'] as num?)?.toDouble() ?? 0.9,
      approachEnabled: j['approachEnabled'] as bool? ?? false,
      approachOn: (j['approachOn'] as Map?)?.map(
            (k, v) => MapEntry(k.toString(), v as bool? ?? true),
          ) ??
          const {},
      approachMinutes: (j['approachMinutes'] as Map?)?.map(
            (k, v) => MapEntry(
                k.toString(), (v as num?)?.toInt() ?? defaultApproachMinutes),
          ) ??
          const {},
      adhanEnabled: (j['adhanEnabled'] as Map?)?.map(
            (k, v) => MapEntry(k.toString(), v as bool? ?? true),
          ) ??
          const {},
      iqamaMinutes: (j['iqamaMinutes'] as Map?)?.map(
            (k, v) => MapEntry(
                k.toString(), (v as num?)?.toInt() ?? defaultIqamaMinutes),
          ) ??
          const {},
    );
  }
}

class HijriDate {
  final int year;
  final int month;
  final int day;
  const HijriDate(this.year, this.month, this.day);

  static const _months = [
    'محرم',
    'صفر',
    'ربيع الأول',
    'ربيع الآخر',
    'جمادى الأولى',
    'جمادى الآخرة',
    'رجب',
    'شعبان',
    'رمضان',
    'شوال',
    'ذو القعدة',
    'ذو الحجة',
  ];

  String get monthName => _months[month - 1];

  /// The Hijri date in the chosen language; the Arabic wording stays for
  /// Arabic and every other language gets its own month names.
  String format() {
    final months = L.t('month.hijriMonths').split(',');
    final name = (month >= 1 && month <= months.length)
        ? months[month - 1]
        : monthName;
    final suffix = L.isArabic ? 'هـ' : L.t('prayer.hijri');
    return '$day $name $year $suffix';
  }

  /// Tabular (civil) Islamic calendar. [offset] shifts the Gregorian day
  /// first, so the user can correct for moon-sighting differences.
  factory HijriDate.fromGregorian(DateTime g, {int offset = 0}) {
    final date = DateTime(g.year, g.month, g.day).add(Duration(days: offset));
    final a = (14 - date.month) ~/ 12;
    final y = date.year + 4800 - a;
    final m = date.month + 12 * a - 3;
    final jd = date.day +
        (153 * m + 2) ~/ 5 +
        365 * y +
        y ~/ 4 -
        y ~/ 100 +
        y ~/ 400 -
        32045;

    var l = jd - 1948440 + 10632;
    final n = (l - 1) ~/ 10631;
    l = l - 10631 * n + 354;
    final j = ((10985 - l) ~/ 5316) * ((50 * l) ~/ 17719) +
        (l ~/ 5670) * ((43 * l) ~/ 15238);
    l = l -
        ((30 - j) ~/ 15) * ((17719 * j) ~/ 50) -
        (j ~/ 16) * ((15238 * j) ~/ 43) +
        29;
    final hm = (24 * l) ~/ 709;
    final hd = l - (709 * hm) ~/ 24;
    final hy = 30 * n + j - 30;
    return HijriDate(hy, hm, hd);
  }
}

const _weekdays = [
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];
const _gregMonths = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

String formatGregorian(DateTime d) {
  final months = L.t('month.gregMonths').split(',');
  final name = months[d.month - 1];
  final suffix = L.isArabic ? ' م' : '';
  return '${d.day} $name ${d.year}$suffix';
}

String weekdayName(DateTime d) => L.t('month.weekdays').split(',')[d.weekday % 7];

String formatClock(DateTime t) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final m = t.minute.toString().padLeft(2, '0');
  final am = L.isArabic ? 'ص' : 'AM';
  final pm = L.isArabic ? 'م' : 'PM';
  return '$h:$m ${t.hour < 12 ? am : pm}';
}

String formatCountdown(Duration d) {
  final total = d.isNegative ? 0 : d.inSeconds;
  final h = (total ~/ 3600).toString().padLeft(2, '0');
  final m = ((total % 3600) ~/ 60).toString().padLeft(2, '0');
  final s = (total % 60).toString().padLeft(2, '0');
  return '$h:$m:$s';
}

class PrayerService {
  PrayerService._();
  static final PrayerService instance = PrayerService._();
  static const _key = 'prayer_settings_v1';

  Future<PrayerSettings> load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_key);
    if (raw == null) return const PrayerSettings();
    try {
      return PrayerSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const PrayerSettings();
    }
  }

  Future<void> save(PrayerSettings s) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_key, jsonEncode(s.toJson()));
  }

  CalculationParameters _params(PrayerSettings s) {
    final CalculationParameters p = switch (s.method) {
      'umm_al_qura' => CalculationMethod.umm_al_qura.getParameters(),
      'muslim_world_league' =>
        CalculationMethod.muslim_world_league.getParameters(),
      'karachi' => CalculationMethod.karachi.getParameters(),
      _ => CalculationMethod.egyptian.getParameters(),
    };
    p.madhab = s.hanafi ? Madhab.hanafi : Madhab.shafi;
    return p;
  }

  /// Automatic (calculated) times for [day], with any manual overrides applied.
  List<PrayerEntry> timesFor(DateTime day, PrayerSettings s) {
    final times = PrayerTimes(
      Coordinates(s.latitude, s.longitude),
      DateComponents(day.year, day.month, day.day),
      _params(s),
    );

    DateTime auto(PrayerKey k) {
      final t = switch (k) {
        PrayerKey.fajr => times.fajr,
        PrayerKey.sunrise => times.sunrise,
        PrayerKey.dhuhr => times.dhuhr,
        PrayerKey.asr => times.asr,
        PrayerKey.maghrib => times.maghrib,
        PrayerKey.isha => times.isha,
      };
      return t.toLocal();
    }

    return PrayerKey.values.map((k) {
      final manual = s.manualTimes[k.name];
      if (manual != null) {
        final parts = manual.split(':');
        final h = int.tryParse(parts.first);
        final m = parts.length > 1 ? int.tryParse(parts[1]) : null;
        if (h != null && m != null) {
          return PrayerEntry(k, DateTime(day.year, day.month, day.day, h, m), true);
        }
      }
      return PrayerEntry(k, auto(k), false);
    }).toList();
  }

  /// The next prayer after [now] (rolls over to tomorrow's Fajr).
  PrayerEntry nextPrayer(DateTime now, PrayerSettings s) {
    for (final e in timesFor(now, s)) {
      if (e.isPrayer && e.time.isAfter(now)) return e;
    }
    final tomorrow = now.add(const Duration(days: 1));
    return timesFor(tomorrow, s).firstWhere((e) => e.key == PrayerKey.fajr);
  }
}
