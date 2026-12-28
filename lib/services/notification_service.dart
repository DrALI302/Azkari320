import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'deep_links.dart';
import 'prayer_service.dart';
import 'reminder_time.dart';
import '../l10n/app_strings.dart';

/// Result of asking for notification permission, so the UI can tell the user
/// exactly what happened instead of silently doing nothing.
enum PermissionOutcome { granted, denied, unavailable, error }


/// Everything the app can actually read about the notification path, so a
/// failure is diagnosable on the device instead of guessed at.
class NotificationDiagnostics {
  final bool initialized;
  final bool notificationsEnabled;
  final bool exactAllowed;
  final bool channelExists;
  final bool channelBlocked;
  final String? channelImportance;
  final bool usingFallbackIcon;
  final bool? batteryExempt;
  final bool? osEnabled;
  final String? installer;
  final String? lastScheduleMode;
  final String? lastError;

  const NotificationDiagnostics({
    required this.initialized,
    required this.notificationsEnabled,
    required this.exactAllowed,
    required this.channelExists,
    required this.channelBlocked,
    required this.channelImportance,
    required this.usingFallbackIcon,
    required this.batteryExempt,
    required this.osEnabled,
    required this.installer,
    required this.lastScheduleMode,
    required this.lastError,
  });
}

/// Wraps flutter_local_notifications for the two daily azkar reminders plus a
/// test notification the user can fire on demand.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const int morningNotificationId = 1001;
  static const int eveningNotificationId = 1002;
  static const int salawatNotificationId = 1005;
  static const int testNotificationId = 1003;
  static const int comebackNotificationId = 1100;
  static const int backupTestNotificationId = 1004;

  /// One id per prayer: 3000 + the index in PrayerKey.
  static const int adhanIdBase = 3000;
  static const int approachIdBase = 3100;

  /// A plain white drawable. Android rejects the adaptive launcher icon as a
  /// notification small icon, and when that happens nothing is ever shown.
  static const String _icon = 'ic_stat_azkari';
  static const String _channelId = 'azkari_reminders';
  static String get _channelName => L.pick('تذكيرات الأذكار', "Azkar reminders");
  static String get _channelDescription => L.pick('تذكيرات أذكار الصباح والمساء اليومية', "The daily morning and evening azkar reminders");

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  /// Last technical failure, shown in the settings screen so a broken
  /// notification path is visible instead of silent.
  String? lastError;

  /// Which Android schedule mode the last scheduled notification actually
  /// used, so the diagnostics can say whether the OS refused alarmClock.
  String? lastScheduleMode;

  /// Puts package:timezone on the device's own zone. Without this, tz.local
  /// is UTC and every wall-clock conversion is a guess.
  Future<void> ensureLocalTimeZone() async {
    try {
      tz_data.initializeTimeZones();
      final name = await _powerChannel.invokeMethod<String>('timeZoneName');
      if (name == null || name.isEmpty) return;
      tz.setLocalLocation(tz.getLocation(name));
    } catch (e) {
      lastError = 'timezone: $e';
    }
  }

  Future<bool> init() async {
    if (_initialized) return true;
    try {
      tz_data.initializeTimeZones();
      await ensureLocalTimeZone();
      await _plugin.initialize(
        onDidReceiveNotificationResponse: (response) =>
            DeepLinks.open(response.payload),
        const InitializationSettings(
          android: AndroidInitializationSettings(_icon),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );
      _initialized = true;
      return true;
    } catch (e) {
      lastError = 'init: $e';
      // A missing drawable (a shrinking build can strip it) must not leave the
      // app with no notifications at all: fall back to the launcher icon.
      try {
        await _plugin.initialize(
          const InitializationSettings(
            android: AndroidInitializationSettings('@mipmap/ic_launcher'),
            iOS: DarwinInitializationSettings(
              requestAlertPermission: false,
              requestBadgePermission: false,
              requestSoundPermission: false,
            ),
          ),
        );
        _initialized = true;
        _usingFallbackIcon = true;
        return true;
      } catch (e2) {
        lastError = 'init: $e / fallback: $e2';
        return false;
      }
    }
  }

  /// True when the dedicated status-bar icon was missing and the launcher icon
  /// is being used instead.
  bool _usingFallbackIcon = false;
  bool get usingFallbackIcon => _usingFallbackIcon;

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  IOSFlutterLocalNotificationsPlugin? get _ios =>
      _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();

  /// Asks for the Android 13+ notification permission (or the iOS one).
  Future<PermissionOutcome> requestPermission() async {
    if (!await init()) return PermissionOutcome.error;
    try {
      final android = _android;
      if (android != null) {
        final granted = await android.requestNotificationsPermission();
        // The plugin returns null when it cannot answer (it was never
        // initialised, or the platform did not report a result). Treating that
        // as "granted" is how the permission silently never got requested, so
        // ask the system for the truth instead.
        final enabled = await _readNotificationsEnabled();
        if (enabled == true) return PermissionOutcome.granted;
        if (granted == false) return PermissionOutcome.denied;
        return enabled == false
            ? PermissionOutcome.denied
            : PermissionOutcome.unavailable;
      }
      final ios = _ios;
      if (ios != null) {
        final granted =
            await ios.requestPermissions(alert: true, badge: true, sound: true);
        return granted == false
            ? PermissionOutcome.denied
            : PermissionOutcome.granted;
      }
      return PermissionOutcome.unavailable;
    } catch (e) {
      lastError = 'permission: $e';
      return PermissionOutcome.error;
    }
  }

  /// Asks for the battery-optimisation exemption, the one switch ColorOS keeps
  /// closed by default and the one that decides whether alarms are delivered
  /// while the app is not in the foreground.
  Future<bool> ensureBatteryExemption() async {
    final already = await batteryExempt();
    if (already == true) return true;
    await openBatterySettings();
    final after = await batteryExempt();
    return after ?? false;
  }

  /// Reads the real system state through the platform channel, so a plugin
  /// that answers null cannot be mistaken for a granted permission.
  Future<bool?> _readNotificationsEnabled() async {
    try {
      return await _powerChannel.invokeMethod<bool>('areNotificationsEnabled');
    } catch (e) {
      lastError = 'channel: $e';
      return null;
    }
  }

  static const MethodChannel _powerChannel = MethodChannel('azkari/power');

  /// Opens the app's own notification screen, where the master toggle lives on
  /// skins that hide it from the permissions list.
  Future<bool> openNotificationSettings() async {
    try {
      final ok = await _powerChannel
          .invokeMethod<bool>('openNotificationSettings');
      return ok ?? false;
    } catch (e) {
      lastError = 'settings: $e';
      return false;
    }
  }

  /// True only in a build compiled with PERSONAL_ADHAN=true, i.e. the one for
  /// his phone. The store build does not carry those two recordings.
  Future<bool> hasPersonalAdhan() async {
    try {
      return await _powerChannel.invokeMethod<bool>('hasPersonalAdhan') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Which of the recordings he supplied are actually compiled into this build,
  /// by key ('islam', 'qatami', 'jazi', 'omar'). A build without them answers
  /// with an empty list, so a label can never point at a missing file.
  Future<List<String>> personalAdhanKeys() async {
    try {
      final list =
          await _powerChannel.invokeListMethod<String>('personalAdhanKeys');
      return list ?? const <String>[];
    } catch (_) {
      return const <String>[];
    }
  }

  /// Whether the OS will let the full-screen adhan open at all. On Android 14+
  /// this is a restricted permission the user can withhold.
  Future<bool> canUseFullScreenIntent() async {
    try {
      return await _powerChannel.invokeMethod<bool>('canUseFullScreenIntent') ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> openFullScreenIntentSettings() async {
    try {
      return await _powerChannel
              .invokeMethod<bool>('openFullScreenIntentSettings') ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// The Android app-standby bucket, the number the system uses to decide how
  /// hard to restrict this app. -1 when it cannot be read.
  Future<int> standbyBucket() async {
    try {
      return await _powerChannel.invokeMethod<int>('standbyBucket') ?? -1;
    } catch (e) {
      lastError = 'standby: $e';
      return -1;
    }
  }

  static String bucketLabel(int bucket) {
    switch (bucket) {
      case 10:
        return 'ACTIVE';
      case 20:
        return 'WORKING_SET';
      case 30:
        return 'FREQUENT';
      case 40:
        return 'RARE';
      case 45:
        return 'RESTRICTED';
      default:
        return L.pick('غير معروف', "Unknown");
    }
  }

  /// Posts a reminder the app missed while it was not running. Honest about
  /// being late: it is not an alarm, it is the app catching up when it opens.
  Future<bool> postLateReminder({
    required String title,
    required String body,
    required int id,
  }) async {
    if (!await init()) return false;
    try {
      await _plugin.show(id, title, body, _details());
      return true;
    } catch (e) {
      lastError = 'late: $e';
      return false;
    }
  }

  /// Which store installed the app. A Chinese ROM can mute a sideloaded app by
  /// default, and the app itself cannot fix that - only the system settings can.
  Future<String?> installerSource() async {
    try {
      return await _powerChannel.invokeMethod<String>('installerSource');
    } catch (e) {
      lastError = 'installer: $e';
      return null;
    }
  }

  /// A test that cannot be blocked by a stale channel: every attempt posts on a
  /// channel id that did not exist a second ago, and the last one on the normal
  /// channel, so the answer says whether the block is channel-level.
  Future<List<String>> runHardFallbackTest() async {
    final results = <String>[];
    if (!await init()) {
      results.add('التهيئة فشلت: ${lastError ?? L.pick('سبب غير معروف', "unknown reason")}');
      return results;
    }
    final stamp = DateTime.now().millisecondsSinceEpoch;
    var id = 2100;
    final fresh = <String, String>{
      'azkari_test_a_$stamp': L.pick('اختبار أ — قناة جديدة عالية الأهمية', "Test A — a new high-importance channel"),
      'azkari_test_b_$stamp': L.pick('اختبار ب — قناة جديدة ثانية بالصوت', "Test B — a second new channel with sound"),
    };
    for (final entry in fresh.entries) {
      try {
        await _android?.createNotificationChannel(
          AndroidNotificationChannel(
            entry.key,
            L.pick('اختبار الإشعارات', "Notification test"),
            description: L.pick('قناة اختبار تُنشأ في اللحظة', "A test channel created on the spot"),
            importance: Importance.max,
            playSound: true,
            enableVibration: true,
          ),
        );
        await _plugin.show(
          id++,
          entry.value,
          L.pick('لو ظهرت دي يبقى المشكلة كانت في القناة القديمة.', "If this one shows, the problem was the old channel."),
          NotificationDetails(
            android: AndroidNotificationDetails(
              entry.key,
              L.pick('اختبار الإشعارات', "Notification test"),
              importance: Importance.max,
              priority: Priority.max,
              playSound: true,
              enableVibration: true,
              category: AndroidNotificationCategory.alarm,
              visibility: NotificationVisibility.public,
            ),
          ),
        );
        results.add('${entry.value}: ${L.pick('اتبعت', 'sent')}');
      } catch (e) {
        results.add('${entry.value}: ${L.pick('فشل', 'failed')} ($e)');
      }
    }
    try {
      await _plugin.show(
        id++,
        L.pick('اختبار ج — القناة الأساسية', "Test C — the main channel"),
        L.pick('لو دي بس اللي ظهرت، القناة القديمة هي المتقفلة.', "If only this one shows, the old channel is the blocked one."),
        _details(),
      );
      results.add('${L.pick('اختبار ج (القناة الأساسية)', 'Test C (the main channel)')}: ${L.pick('اتبعت', 'sent')}');
    } catch (e) {
      results.add('${L.pick('اختبار ج', 'Test C')}: ${L.pick('فشل', 'failed')} ($e)');
    }
    return results;
  }

  Future<bool> notificationsEnabled() async {
    if (!await init()) return false;
    try {
      return await _android?.areNotificationsEnabled() ?? true;
    } catch (e) {
      lastError = 'enabled: $e';
      return false;
    }
  }

  /// Android 12+ only lets an app use exact alarms if the user allows it.
  Future<bool> canScheduleExact() async {
    if (!await init()) return false;
    try {
      return await _android?.canScheduleExactNotifications() ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Opens the system screen where the user allows exact alarms.
  Future<void> requestExactPermission() async {
    if (!await init()) return;
    try {
      await _android?.requestExactAlarmsPermission();
      return;
    } catch (e) {
      lastError = 'exact: $e';
    }
    try {
      await _powerChannel.invokeMethod<bool>('openExactAlarmSettings');
    } catch (e) {
      lastError = 'exact settings: $e';
    }
  }

  /// Schedules one adhan notification at the exact prayer time, on the same
  /// alarm path as the reminders so it inherits whatever works on the device.
  Future<bool> scheduleAdhan({
    required int id,
    required DateTime at,
    required String prayerName,
    String sound = 'cc0',
    bool fullScreen = true,
  }) {
    if (sound == 'silent') {
      // A silent adhan is still a notification, on its own channel so it never
      // inherits the sound of the others.
      return _scheduleAdhanNotification(
        id: id,
        when: at,
        prayerName: prayerName,
        details: NotificationDetails(
          android: AndroidNotificationDetails(
            'azkari_adhan_silent',
            L.pick('الأذان (صامت)', "The adhan (silent)"),
            channelDescription: L.pick('تنبيه وقت الصلاة بدون صوت', "The prayer alert without sound"),
            importance: Importance.high,
            priority: Priority.high,
            playSound: false,
            enableVibration: true,
            category: AndroidNotificationCategory.alarm,
          ),
        ),
      );
    }

    final channelId = switch (sound) {
      'ccsa' => 'azkari_adhan_ccsa',
      'omar' => 'azkari_adhan_omar',
      'islam' => 'azkari_adhan_islam',
      'qatami' => 'azkari_adhan_qatami',
      'jazi' => 'azkari_adhan_jazi',
      _ => 'azkari_adhan_cc0',
    };
    // A file from the phone plays on the adhan screen; the notification itself
    // still needs a sound the system owns, so it uses the built-in clip.
    final effective = sound == 'custom' ? 'cc0' : sound;
    final channelName = switch (sound) {
      'ccsa' => L.pick('الأذان (تسجيل ٢)', "The adhan (recording 2)"),
      'omar' => L.pick('الأذان — عمر هشام', "The adhan — Omar Hisham"),
      'islam' => L.pick('الأذان — إسلام صبحي', "The adhan — Islam Sobhi"),
      'qatami' => L.pick('الأذان — ناصر القطامي', "The adhan — Nasser Al-Qatami"),
      'jazi' => L.pick('الأذان — محمد جازي', "The adhan — Mohamed Jazi"),
      _ => L.pick('الأذان (تسجيل ١)', "The adhan (recording 1)"),
    };
    final raw = switch (effective) {
      'ccsa' => 'adhan_ccsa',
      'omar' => 'adhan_omar',
      'islam' => 'adhan_islam',
      'qatami' => 'adhan_qatami',
      'jazi' => 'adhan_jazi',
      _ => 'adhan_cc0',
    };

    return _scheduleAdhanNotification(
      id: id,
      when: at,
      prayerName: prayerName,
      details: NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          channelDescription: L.pick('أذان الصلاة بصوت كامل', "The prayer adhan at full volume"),
          importance: Importance.max,
          priority: Priority.max,
          playSound: true,
          sound: effective == 'default'
              ? null
              : RawResourceAndroidNotificationSound(raw),
          enableVibration: true,
          category: AndroidNotificationCategory.alarm,
          audioAttributesUsage: AudioAttributesUsage.alarm,
          fullScreenIntent: fullScreen,
          visibility: NotificationVisibility.public,
        ),
      ),
    );
  }

  Future<bool> _scheduleAdhanNotification({
    required int id,
    required DateTime when,
    required String prayerName,
    required NotificationDetails details,
  }) async {
    if (!await init()) return false;
    const modes = <AndroidScheduleMode>[
      AndroidScheduleMode.alarmClock,
      AndroidScheduleMode.exactAllowWhileIdle,
    ];
    for (final mode in modes) {
      try {
        await _plugin.zonedSchedule(
          id,
          L.pick(L.pick('حان وقت صلاة $prayerName', "It is time for $prayerName"), "It is time for $prayerName"),
          L.pick('الله أكبر — قم إلى الصلاة، تقبل الله.', "Allahu akbar — stand for the prayer, may Allah accept it."),
          tz.TZDateTime.from(when, tz.local),
          details,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          androidScheduleMode: mode,
          payload: 'adhan:$prayerName',
        );
        lastScheduleMode = mode.name;
        return true;
      } catch (e) {
        lastError = 'adhan($mode): $e';
      }
    }
    return false;
  }

  /// Routes a tapped reminder to its screen, whether the app was running or
  /// cold-started by the tap.
  Future<void> handleNotificationRoute() async {
    try {
      if (!await init()) return;
      final details = await _plugin.getNotificationAppLaunchDetails();
      final payload = details?.notificationResponse?.payload;
      if (payload != null && payload.isNotEmpty) DeepLinks.open(payload);
    } catch (e) {
      lastError = 'route: $e';
    }
  }

  /// If the app was opened by an adhan notification, hand it to the native
  /// full-screen screen with the prayer's own sound and volume.
  Future<void> handleAdhanLaunch(PrayerSettings settings) async {
    try {
      if (!await init()) return;
      final details = await _plugin.getNotificationAppLaunchDetails();
      final payload = details?.notificationResponse?.payload;
      if (payload == null || !payload.startsWith('adhan:')) return;
      final prayer = payload.substring('adhan:'.length);
      PrayerKey? key;
      for (final k in PrayerKey.values) {
        if (kPrayerNames[k] == prayer) key = k;
      }
      if (key == null) return;
      await showAdhanScreen(
        prayer: prayer,
        sound: settings.soundFor(key),
        volume: settings.adhanVolume,
        path: settings.customFileFor(key) ?? '',
      );
    } catch (e) {
      lastError = 'adhan launch: $e';
    }
  }

  /// Opens the native full-screen adhan screen. It lives outside Flutter so it
  /// can open and play when the app itself is not running.
  Future<bool> showAdhanScreen({
    required String prayer,
    required String sound,
    required double volume,
    String path = '',
    DateTime? prayerTime,
    int iqamaMinutes = 15,
  }) async {
    try {
      final ok = await _powerChannel.invokeMethod<bool>('showAdhanScreen', {
        'prayer': prayer,
        'sound': sound,
        'volume': volume,
        'path': path,
        // The screen counts down to the iqama from the prayer itself, so a
        // recording that starts late never pushes the iqama back.
        'prayerAt': prayerTime?.millisecondsSinceEpoch ?? 0,
        'iqamaMinutes': iqamaMinutes,
      });
      return ok ?? false;
    } catch (e) {
      lastError = 'adhan screen: $e';
      return false;
    }
  }

  /// Arms one adhan alarm per prayer for the next occurrence of each, on the
  /// same path the reminders use. Called on launch and whenever the switches
  /// change, so the schedule always matches the settings.
  Future<void> syncAdhan(PrayerSettings settings) async {
    if (!await init()) return;
    await cancelAdhan();
    final prayer = PrayerService.instance;
    final now = DateTime.now();
    final entries = <PrayerEntry>[
      ...prayer.timesFor(now, settings),
      ...prayer.timesFor(now.add(const Duration(days: 1)), settings),
    ];
    for (final key in PrayerKey.values) {
      if (!settings.adhanFor(key)) continue;
      PrayerEntry? next;
      for (final entry in entries) {
        if (entry.key == key && entry.time.isAfter(now)) {
          next = entry;
          break;
        }
      }
      if (next == null) continue;
      await scheduleAdhan(
        id: adhanIdBase + key.index,
        at: next.time,
        prayerName: next.name,
        sound: settings.soundFor(key),
        fullScreen: settings.adhanFullScreen,
      );
    }
  }

  Future<void> cancelAdhan() async {
    await init();
    for (var i = 0; i < 6; i++) {
      await _plugin.cancel(adhanIdBase + i);
      await _plugin.cancel(adhanIdBase + i + 100);
    }
  }

  /// A notice a few minutes before the adhan, per prayer, on the same exact
  /// alarm path as the adhan itself so it inherits whatever works on the
  /// device. Its own channel, so turning it on never changes the adhan's sound.
  Future<bool> scheduleApproach({
    required int id,
    required DateTime at,
    required String prayerName,
    required int minutes,
  }) async {
    if (!await init()) return false;
    const modes = <AndroidScheduleMode>[
      AndroidScheduleMode.alarmClock,
      AndroidScheduleMode.exactAllowWhileIdle,
    ];
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        'azkari_approach',
        L.pick('اقتراب الصلاة', "The prayer is near"),
        channelDescription: L.pick('تنبيه قبل الأذان بدقائق', "An alert a few minutes before the adhan"),
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        category: AndroidNotificationCategory.reminder,
      ),
    );
    for (final mode in modes) {
      try {
        await _plugin.zonedSchedule(
          id,
          L.pick('قربت صلاة $prayerName', "$prayerName is near"),
          minutes == 0
              ? L.pick(L.pick('حان وقت صلاة $prayerName', "It is time for $prayerName"), "It is time for $prayerName")
              : L.pick('باقي $minutes دقيقة على أذان $prayerName', "$minutes minutes to the $prayerName adhan"),
          tz.TZDateTime.from(at, tz.local),
          details,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          androidScheduleMode: mode,
          payload: 'approach:$prayerName',
        );
        lastScheduleMode = mode.name;
        return true;
      } catch (e) {
        lastError = 'approach($mode): $e';
      }
    }
    return false;
  }

  /// Arms the approach notices for the next occurrence of every prayer he
  /// switched on. Same shape as [syncAdhan]: called on launch and whenever the
  /// switches change, so the schedule always matches the settings.
  Future<void> syncApproach(PrayerSettings settings) async {
    if (!await init()) return;
    await cancelApproach();
    if (!settings.approachEnabled) return;
    final prayer = PrayerService.instance;
    final now = DateTime.now();
    final entries = <PrayerEntry>[
      ...prayer.timesFor(now, settings),
      ...prayer.timesFor(now.add(const Duration(days: 1)), settings),
    ];
    for (final key in PrayerKey.values) {
      if (!settings.approachFor(key)) continue;
      PrayerEntry? next;
      for (final entry in entries) {
        if (entry.key == key && entry.time.isAfter(now)) {
          next = entry;
          break;
        }
      }
      if (next == null) continue;
      final minutes = settings.approachMinutesFor(key);
      final at = next.time.subtract(Duration(minutes: minutes));
      if (!at.isAfter(now)) continue;
      await scheduleApproach(
        id: approachIdBase + key.index,
        at: at,
        prayerName: next.name,
        minutes: minutes,
      );
    }
  }

  /// A daily reminder for one of the extra sections (قيام الليل، يوم الجمعة،
  /// رمضان، تكبيرات العيد). Each carries its own id range and its own channel,
  /// so switching one on never changes the sound of another.
  Future<bool> scheduleSpecial({
    required int id,
    required String channelId,
    required String channelName,
    required TimeOfDay time,
    required String title,
    required String body,
    String? payload,
  }) async {
    if (!await init()) return false;
    final when = _nextInstanceOf(time);
    const modes = <AndroidScheduleMode>[
      AndroidScheduleMode.alarmClock,
      AndroidScheduleMode.exactAllowWhileIdle,
    ];
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: channelName,
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        category: AndroidNotificationCategory.reminder,
      ),
    );
    for (final mode in modes) {
      try {
        await _plugin.zonedSchedule(
          id,
          title,
          body,
          when,
          details,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          androidScheduleMode: mode,
          matchDateTimeComponents: DateTimeComponents.time,
          payload: payload,
        );
        lastScheduleMode = mode.name;
        return true;
      } catch (e) {
        lastError = 'special($mode): $e';
      }
    }
    return false;
  }

  Future<void> cancelSpecial(int id) async {
    await init();
    await _plugin.cancel(id);
  }

  Future<void> cancelApproach() async {
    await init();
    for (var i = 0; i < 6; i++) {
      await _plugin.cancel(approachIdBase + i);
    }
  }

  Future<bool> scheduleMorningReminder(TimeOfDay time,
          {bool sound = true}) =>
      _schedule(
        id: morningNotificationId,
        time: time,
        title: L.pick('أذكار الصباح', "Morning azkar"),
        body: L.pick('حان وقت أذكار الصباح، بادر بذكر الله 🌅', "The time for the morning azkar has come, begin with the remembrance of Allah 🌅"),
        payload: DeepLinks.morningAzkar,
        sound: sound,
      );

  /// The salawat reminder carries its own count so the notification itself
  /// tells him what to do, and opens the counter when tapped.
  Future<bool> scheduleSalawatReminder(TimeOfDay time, int target,
          {bool sound = true}) =>
      _schedule(
        id: salawatNotificationId,
        time: time,
        title: L.pick('الصلاة على النبي ﷺ', "Salawat on the Prophet ﷺ"),
        body: L.pick('صلّ على النبي ﷺ $target مرة', "Send salawat on the Prophet ﷺ $target times"),
        payload: DeepLinks.salawatCounter,
        sound: sound,
      );

  /// Arms the salawat reminder as a cadence: the first one at [start], then one
  /// every [intervalMinutes] until [repeat] of them are armed. Each carries the
  /// count he chose, and each opens the counter when tapped.
  Future<int> scheduleSalawatCadence({
    required TimeOfDay start,
    required int intervalMinutes,
    required int repeat,
    required int target,
    bool sound = true,
  }) async {
    await cancelSalawatReminder();
    if (!await init()) return 0;
    final now = DateTime.now();
    var armed = 0;
    final count = repeat.clamp(1, 48);
    for (var k = 0; k < count; k++) {
      var at = DateTime(now.year, now.month, now.day, start.hour, start.minute)
          .add(Duration(minutes: intervalMinutes * k));
      if (!at.isAfter(now)) {
        at = at.add(const Duration(days: 1));
      }
      final ok = await _zonedSchedule(
        id: salawatNotificationId + k,
        when: tz.TZDateTime.from(at, tz.local),
        title: L.pick('الصلاة على النبي ﷺ', "Salawat on the Prophet ﷺ"),
        body: L.pick('صلّ على النبي ﷺ $target مرة', "Send salawat on the Prophet ﷺ $target times"),
        repeatDaily: false,
        payload: DeepLinks.salawatCounter,
        sound: sound,
      );
      if (ok) armed++;
    }
    return armed;
  }

  Future<void> cancelSalawatReminder() async {
    await init();
    for (var k = 0; k <= 48; k++) {
      await _plugin.cancel(salawatNotificationId + k);
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      for (var k = 0; k <= 48; k++) {
        await prefs.remove('reminder_next_${salawatNotificationId + k}');
      }
    } catch (_) {
      // Nothing to clear.
    }
  }

  Future<bool> scheduleEveningReminder(TimeOfDay time,
          {bool sound = true}) =>
      _schedule(
        id: eveningNotificationId,
        time: time,
        title: L.pick('أذكار المساء', "Evening azkar"),
        body: L.pick('حان وقت أذكار المساء، اختم يومك بذكر الله 🌙', "The time for the evening azkar has come, close your day with the remembrance of Allah 🌙"),
        payload: DeepLinks.eveningAzkar,
        sound: sound,
      );

  /// Fires one notification about ten seconds from now so the user can confirm
  /// the whole path works (permission, channel, alarm) on the spot.
  Future<bool> showTestNotification() async {
    if (!await init()) return false;
    final when = tz.TZDateTime.from(
      DateTime.now().add(const Duration(seconds: 10)).toUtc(),
      tz.UTC,
    );
    final ok = await _zonedSchedule(
      id: testNotificationId,
      when: when,
      title: L.pick('التنبيهات شغالة ✅', "Alerts are working ✅"),
      body: L.pick('دي تجربة من تطبيق أذكاري، التذكيرات اليومية هتوصل بنفس الشكل.', "This is a test from Azkari; the daily reminders arrive the same way."),
      repeatDaily: false,
    );
    // A second, independent alarm on a different path two minutes later. The
    // plugin ties the alarm to the notification id, so this can only be a
    // separate id - which is why it is armed for the test only, where a second
    // notification is proof rather than a duplicate every day.
    try {
      await _plugin.zonedSchedule(
        backupTestNotificationId,
        L.pick('التنبيهات شغالة ✅ (المسار الاحتياطي)', "Alerts are working ✅ (the fallback route)"),
        L.pick('وصلت من المسار الاحتياطي: التنبيه الأساسي اتأجل أو النظام منعه.', "It came on the fallback route: the main alert was delayed or blocked by the system."),
        when.add(const Duration(minutes: 2)),
        _details(),
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      );
    } catch (e) {
      lastError = 'backup: $e';
    }
    return ok;
  }


  /// Posts a notification right now. This asks only one question: can this
  /// device show a notification from this app at all?
  Future<bool> showImmediateTest() async {
    if (!await init()) return false;
    final details = _details();
    try {
      await _plugin.show(
        testNotificationId,
        L.pick('الإشعارات شغالة ✅', "Notifications are working ✅"),
        L.pick('لو شفت الرسالة دي، إذن الإشعارات والقناة تمام.', "If you can see this message, the permission and the channel are fine."),
        details,
      );
      return true;
    } catch (e) {
      lastError = 'show: $e';
      return false;
    }
  }

  static const MethodChannel _power = MethodChannel('azkari/power');

  /// Whether Android is exempting the app from battery optimisation. Without
  /// it, ColorOS and MIUI can drop a scheduled alarm silently.
  Future<bool?> batteryExempt() async {
    try {
      return await _power.invokeMethod<bool>('isIgnoringBatteryOptimizations');
    } catch (_) {
      return null;
    }
  }

  /// Opens the system screen where the user can allow the app to run
  /// unrestricted in the background.
  Future<void> openBatterySettings() async {
    try {
      await _power.invokeMethod<bool>('openBatteryOptimizationSettings');
    } catch (e) {
      lastError = 'battery settings: $e';
    }
  }

  /// Reads the real state of every notification switch we can query.
  Future<NotificationDiagnostics> diagnose() async {
    final ok = await init();
    var enabled = false;
    var exact = false;
    var channelExists = false;
    var channelBlocked = false;
    String? importance;
    try {
      enabled = await _android?.areNotificationsEnabled() ?? false;
      exact = await _android?.canScheduleExactNotifications() ?? false;
      final channels = await _android?.getNotificationChannels();
      if (channels != null) {
        for (final c in channels) {
          if (c.id == _channelId) {
            channelExists = true;
            importance = c.importance.name;
            channelBlocked = c.importance == Importance.none;
          }
        }
      }
    } catch (e) {
      lastError = 'diagnose: $e';
    }
    return NotificationDiagnostics(
      initialized: ok,
      notificationsEnabled: enabled,
      exactAllowed: exact,
      channelExists: channelExists,
      channelBlocked: channelBlocked,
      channelImportance: importance,
      usingFallbackIcon: _usingFallbackIcon,
      batteryExempt: await batteryExempt(),
      osEnabled: await _readNotificationsEnabled(),
      installer: await installerSource(),
      lastScheduleMode: lastScheduleMode,
      lastError: lastError,
    );
  }

  /// Android caches the user's block per channel id, so the way out of a
  /// blocked channel is a fresh id, not a new notification on the old one.
  Future<void> recreateChannel() async {
    if (!await init()) return;
    try {
      await _android?.deleteNotificationChannel(_channelId);
      await _android?.createNotificationChannel(
        AndroidNotificationChannel(
          _channelId,
          _channelName,
          description: _channelDescription,
          importance: Importance.high,
          playSound: true,
        ),
      );
      lastError = null;
    } catch (e) {
      lastError = 'recreateChannel: $e';
    }
  }

  /// A reminder with its own short spoken line as the channel sound.
  NotificationDetails _voiceDetails(
    String channelId,
    String channelName,
    String clip,
  ) =>
      NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          channelDescription: L.pick('تنبيه بجملة قصيرة بصوت مسموع', "A short alert with an audible sound"),
          icon: _usingFallbackIcon ? null : _icon,
          importance: Importance.max,
          priority: Priority.max,
          playSound: true,
          sound: RawResourceAndroidNotificationSound(clip),
          enableVibration: true,
          category: AndroidNotificationCategory.reminder,
          audioAttributesUsage: AudioAttributesUsage.notification,
        ),
        iOS: const DarwinNotificationDetails(),
      );

  /// The same reminder, on a channel with no sound, for the per-reminder sound
  /// switch. A channel's sound cannot be changed after it is created, so the
  /// silent variant needs its own id.
  NotificationDetails _silentDetails() => NotificationDetails(
        android: AndroidNotificationDetails(
          'azkari_reminders_silent',
          L.pick('تذكيرات الأذكار (بدون صوت)', "Azkar reminders (silent)"),
          channelDescription: L.pick('تذكيرات أذكار الصباح والمساء بدون صوت', "The morning and evening azkar reminders without sound"),
          icon: _usingFallbackIcon ? null : _icon,
          importance: Importance.high,
          priority: Priority.high,
          playSound: false,
          enableVibration: true,
        ),
        iOS: const DarwinNotificationDetails(presentSound: false),
      );

  NotificationDetails _details() => NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: _channelDescription,
          icon: _usingFallbackIcon ? null : _icon,
          importance: Importance.high,
          priority: Priority.high,
          enableVibration: true,
        ),
        iOS: const DarwinNotificationDetails(),
      );

  Future<void> cancelMorningReminder() async {
    await init();
    await _plugin.cancel(morningNotificationId);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('reminder_next_$morningNotificationId');
    } catch (_) {
      // Nothing to clear.
    }
  }

  Future<void> cancelEveningReminder() async {
    await init();
    await _plugin.cancel(eveningNotificationId);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('reminder_next_$eveningNotificationId');
    } catch (_) {
      // Nothing to clear.
    }
  }

  /// One light nudge, seven days after the app was last opened.
  ///
  /// Every launch re-arms it, so it can only ever arrive after a full quiet
  /// week, and it is a single dhikr rather than a reminder of everything he
  /// has not done. There is no daily version of this on purpose.
  Future<void> scheduleComebackReminder() async {
    try {
      if (!await init()) return;
      await _plugin.cancel(comebackNotificationId);
      final inAWeek = tz.TZDateTime.now(tz.local).add(const Duration(days: 7));
      final at = tz.TZDateTime(
        tz.local,
        inAWeek.year,
        inAWeek.month,
        inAWeek.day,
        10,
        0,
      );
      await _zonedSchedule(
        id: comebackNotificationId,
        when: at,
        title: L.pick('أذكاري', 'Azkari'),
        body: L.pick(
          'سبحان الله وبحمده — دقيقة واحدة وترجع.',
          'One dhikr, one minute.',
        ),
        repeatDaily: false,
        sound: false,
      );
    } catch (_) {
      // A reminder that cannot be armed is not worth a crash.
    }
  }

  Future<bool> _schedule({
    required int id,
    required TimeOfDay time,
    required String title,
    required String body,
    String? payload,
    bool sound = true,
  }) async {
    if (!await init()) return false;
    final when = _nextInstanceOf(time);
    final ok = await _zonedSchedule(
      id: id,
      when: when,
      title: title,
      body: body,
      repeatDaily: true,
      payload: payload,
      sound: sound,
    );
    // Read-back value for the reminders screen: the exact local instant that
    // was handed to the system, not a recomputation.
    try {
      final prefs = await SharedPreferences.getInstance();
      // Stored as the local wall clock the user picked, with no zone attached,
      // so reading it back cannot shift it.
      final local = DateTime(
        when.year,
        when.month,
        when.day,
        when.hour,
        when.minute,
      );
      await prefs.setString('reminder_next_$id', local.toIso8601String());
    } catch (_) {
      // The line falls back to the computed value.
    }
    return ok;
  }

  Future<bool> _zonedSchedule({
    required int id,
    required tz.TZDateTime when,
    required String title,
    required String body,
    required bool repeatDaily,
    String? payload,
    bool sound = true,
  }) async {
    // Each reminder has its own voice clip and its own channel id: a channel's
    // sound is fixed when it is created, so a clip can only arrive on a channel
    // that has never existed before.
    String? clip;
    String? channelId;
    String? channelName;
    switch (id) {
      case morningNotificationId:
        clip = 'reminder_morning';
        channelId = 'azkari_reminders_morning_v1';
        channelName = L.pick('تذكير أذكار الصباح', "Morning azkar reminder");
      case eveningNotificationId:
        clip = 'reminder_evening';
        channelId = 'azkari_reminders_evening_v1';
        channelName = L.pick('تذكير أذكار المساء', "Evening azkar reminder");
      // The salawat cadence arms several notifications from the same base id,
      // so the whole range belongs to the same clip and channel.
      case >= salawatNotificationId && <= salawatNotificationId + 48:
        clip = 'reminder_salawat';
        channelId = 'azkari_reminders_salawat_v1';
        channelName = L.pick('تذكير الصلاة على النبي', "Salawat reminder");
    }

    final details = !sound
        ? _silentDetails()
        : (clip != null && channelId != null && channelName != null
            ? _voiceDetails(channelId, channelName, clip)
            : _details());

    // ColorOS (and MIUI) defer ordinary exact alarms, sometimes indefinitely.
    // setAlarmClock semantics - the same thing a clock app uses - are the ones
    // those ROMs keep, so try that first and fall back only if the OS refuses.
    const modes = <AndroidScheduleMode>[
      AndroidScheduleMode.alarmClock,
      AndroidScheduleMode.exactAllowWhileIdle,
      AndroidScheduleMode.inexactAllowWhileIdle,
    ];

    final failures = <String>[];
    for (final mode in modes) {
      try {
        await _plugin.zonedSchedule(
          id,
          title,
          body,
          when,
          details,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          androidScheduleMode: mode,
          matchDateTimeComponents:
              repeatDaily ? DateTimeComponents.time : null,
          payload: payload,
        );
        lastScheduleMode = mode.name;
        lastError = null;
        return true;
      } catch (e) {
        failures.add('${mode.name}: $e');
      }
    }
    lastScheduleMode = null;
    lastError = 'schedule: ${failures.join(' | ')}';

    // Last resort for the test button: show it straight away so the user at
    // least learns whether the notification itself can appear.
    if (!repeatDaily) {
      try {
        await _plugin.show(id, title, body, details);
        lastScheduleMode = 'immediateFallback';
        return true;
      } catch (e) {
        lastError = 'show: $e';
      }
    }
    return false;
  }

  /// Builds the next occurrence of [time] in the device's own wall clock and
  /// hands it to the scheduler in UTC. Android/iOS give Dart a short zone name
  /// ("EET", "GMT+02:00"), which package:timezone cannot resolve, so we let
  /// the platform do the conversion instead. The schedule is rebuilt on every
  /// app launch, so a DST change corrects itself the next time the app opens.
  /// The exact instant to hand the scheduler. The wall clock comes from plain
  /// Dart on the device's own zone, and TZDateTime.from preserves that instant
  /// whatever zone package:timezone believes is local - which is how a wrong
  /// tz.local turned 10:59 into 12:58 on his phone.
  tz.TZDateTime _nextInstanceOf(TimeOfDay time) {
    final armedLocal = scheduleInstant(DateTime.now(), time.hour, time.minute);
    return tz.TZDateTime.from(armedLocal, tz.local);
  }
}
