import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'l10n/app_strings.dart';
import 'models/app_settings.dart';
import 'screens/azkar_screen.dart';
import 'screens/home_screen.dart';
import 'screens/menu_screen.dart';
import 'screens/salawat_screen.dart';
import 'screens/prayer_azkar_screen.dart';
import 'screens/tasbeeh_screen.dart';
import 'screens/prayer_dashboard_screen.dart';
import 'screens/splash_screen.dart';
import 'services/deep_links.dart';
import 'services/haptics.dart';
import 'services/home_widget_service.dart';
import 'services/notification_service.dart';
import 'services/prayer_service.dart';
import 'services/storage_service.dart';
import 'services/wird_service.dart';
import 'services/tasbeeh_bar_service.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Every face the app uses is bundled in assets/google_fonts, so the font
  // package must never reach the network - and the app does not ask Android
  // for the internet permission at all.
  GoogleFonts.config.allowRuntimeFetching = false;
  runApp(const AzkariApp());
}

class AzkariApp extends StatefulWidget {
  const AzkariApp({super.key});

  @override
  State<AzkariApp> createState() => _AzkariAppState();
}

class _AzkariAppState extends State<AzkariApp> with WidgetsBindingObserver {
  final _storage = StorageService.instance;
  final _navigatorKey = GlobalKey<NavigatorState>();
  AppSettings _settings = const AppSettings();
  bool _settingsLoaded = false;
  bool _showSplash = true;
  bool _showDashboard = false;
  int _epoch = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    DeepLinks.pending.addListener(_handleDeepLink);
    // A tap on the widget or the tasbeeh bar can land while the app is already
    // running; native pushes the route over this channel.
    const MethodChannel('azkari/widget').setMethodCallHandler((call) async {
      if (call.method == 'route') {
        final route = call.arguments as String?;
        if (route != null) _openRoute(route);
      }
      return null;
    });
    _loadSettings();
  }

  /// Opens what a widget or notification-bar tap asked for.
  void _openRoute(String route) {
    final navigator = _navigatorKey.currentState;
    if (navigator == null) return;
    if (route == 'tasbeeh') {
      navigator.push<void>(
        MaterialPageRoute(builder: (_) => const TasbeehScreen()),
      );
    } else if (route == 'prayer_azkar') {
      // The adhan screen hands over here once the iqama has passed.
      navigator.push<void>(
        MaterialPageRoute(builder: (_) => const PrayerAzkarScreen()),
      );
    } else if (route == 'prayer') {
      navigator.push<void>(
        MaterialPageRoute(
          builder: (_) => PrayerDashboardScreen(
            continueLabel: L.pick('رجوع', "Back"),
            onContinue: () => navigator.pop(),
          ),
        ),
      );
    }
  }

  /// The widget's prayer countdown and the shade's counter are refreshed on
  /// every launch and resume, so the home screen never shows yesterday's time.
  Future<void> _syncWidgets(AppSettings settings) async {
    await TasbeehBarService.syncFromSettings(settings.tasbeehBarEnabled);
    final sections = await StorageService.instance.loadSections();
    await WirdService.instance.refresh(sections);
    final streak = await WirdService.instance.streak();
    await HomeWidgetService.refresh(wirdStreak: streak);
  }

  Future<void> _handleWidgetRoute() async {
    final route = await HomeWidgetService.consumeRoute();
    if (route == null || !mounted) return;
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!mounted) return;
    _openRoute(route);
  }

  @override
  void dispose() {
    DeepLinks.pending.removeListener(_handleDeepLink);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// A tapped reminder lands on its own screen, cold start or not.
  Future<void> _handleDeepLink() async {
    final payload = DeepLinks.pending.value;
    if (payload == null) return;
    DeepLinks.consume();
    // Let the first frame settle before navigating.
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!mounted) return;
    final navigator = _navigatorKey.currentState;
    if (navigator == null) return;

    // An adhan tap must open the adhan screen for that prayer, not an azkar
    // section: the payload says which prayer, and the screen is the same one
    // the full-screen intent opens.
    if (payload.startsWith('adhan:')) {
      final prayer = payload.substring('adhan:'.length);
      final settings = await PrayerService.instance.load();
      PrayerKey? key;
      for (final k in PrayerKey.values) {
        if (kPrayerNames[k] == prayer) key = k;
      }
      // The prayer's own time and its iqama delay travel with the screen, so
      // the iqama counts down from the prayer and not from when the recording
      // happened to end.
      DateTime? prayerAt;
      if (key != null) {
        for (final entry in PrayerService.instance.timesFor(DateTime.now(), settings)) {
          if (entry.key == key) prayerAt = entry.time;
        }
      }
      await NotificationService.instance.showAdhanScreen(
        prayer: prayer,
        sound: key == null ? 'cc0' : settings.soundFor(key),
        volume: settings.adhanVolume,
        path: key == null ? '' : (settings.customFileFor(key) ?? ''),
        prayerTime: prayerAt,
        iqamaMinutes: key == null
            ? PrayerSettings.defaultIqamaMinutes
            : settings.iqamaMinutesFor(key),
      );
      return;
    }

    // An approach-time tap lands on the prayer times, where the time he was
    // warned about is on screen.
    if (payload.startsWith('approach:')) {
      navigator.push<void>(
        MaterialPageRoute(
          builder: (_) => PrayerDashboardScreen(
            continueLabel: L.pick('رجوع', "Back"),
            onContinue: () => navigator.pop(),
          ),
        ),
      );
      return;
    }

    if (payload == DeepLinks.salawatCounter) {
      navigator.push<void>(
        MaterialPageRoute(builder: (_) => const SalawatScreen()),
      );
      return;
    }

    final wanted = payload == DeepLinks.eveningAzkar ? 'مساء' : 'صباح';
    final sections = await _storage.loadSections();
    if (!mounted) return;
    for (final section in sections) {
      if (section.name.contains(wanted)) {
        navigator.push<void>(
          MaterialPageRoute(
            builder: (_) => AzkarScreen(
              sectionId: section.id,
              settings: _settings,
            ),
          ),
        );
        return;
      }
    }
    // No matching section: open the azkar list rather than the grid.
    navigator.push<void>(
      MaterialPageRoute(
        builder: (_) => HomeScreen(
          settings: _settings,
          onSettingsChanged: _onSettingsChanged,
        ),
      ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _settingsLoaded) {
      _dailyReset();
      unawaited(_syncWidgets(_settings));
    }
  }

  Future<void> _dailyReset() async {
    final didReset = await _storage.resetCountersIfNewDay(
      enabled: _settings.dailyResetEnabled,
    );
    if (didReset && mounted) setState(() => _epoch++);
  }

  Future<void> _loadSettings() async {
    final settings = await _storage.loadSettings();
    if (!mounted) return;
    final prayer = await PrayerService.instance.load();
    Haptics.level = settings.vibrationLevel;
    await _storage.resetCountersIfNewDay(enabled: settings.dailyResetEnabled);
    if (!mounted) return;
    L.lang = settings.language;
    setState(() {
      _settings = settings;
      _showDashboard = prayer.showAfterSplash;
      _settingsLoaded = true;
    });
    unawaited(_syncReminders(settings));
    unawaited(_askOnceForBatteryExemption());
    unawaited(_syncAdhan());
    unawaited(_catchUpMissedReminder(settings));
    unawaited(_handleAdhanLaunch());
    unawaited(_syncWidgets(settings));
    unawaited(_handleWidgetRoute());
    // Re-armed on every launch, so it can only land after a quiet week.
    unawaited(NotificationService.instance.scheduleComebackReminder());
    unawaited(NotificationService.instance.handleNotificationRoute());
  }

  /// The full-screen adhan opens from a notification; this is the hand-off.
  Future<void> _handleAdhanLaunch() async {
    try {
      final prayer = await PrayerService.instance.load();
      await NotificationService.instance.handleAdhanLaunch(prayer);
    } catch (_) {
      // Nothing to hand off.
    }
  }

  /// Last-resort path: if a reminder's time passed while the app was not
  /// running, say so when it next opens instead of letting the day pass
  /// silently. The notification states plainly that it is late.
  Future<void> _catchUpMissedReminder(AppSettings settings) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now();
      final today = '${now.year}-${now.month.toString().padLeft(2, '0')}-'
          '${now.day.toString().padLeft(2, '0')}';
      final notifications = NotificationService.instance;

      Future<void> check({
        required bool enabled,
        required int hour,
        required int minute,
        required String postedKey,
        required int id,
        required String title,
        required String label,
      }) async {
        if (!enabled) return;
        final due = DateTime(now.year, now.month, now.day, hour, minute);
        if (now.isBefore(due.add(const Duration(minutes: 5)))) return;
        if (prefs.getString(postedKey) == today) return;
        final ok = await notifications.postLateReminder(
          id: id,
          title: title,
          body: L.pick('فات معاد تذكير $label النهاردة — دي رسالة متأخرة، ', "The $label reminder time passed today — this is a late message, ") +
              L.pick('مش تنبيه في وقته.', "not an alert at its time."),
        );
        if (ok) await prefs.setString(postedKey, today);
      }

      await check(
        enabled: settings.morningReminderEnabled,
        hour: settings.morningReminderHour,
        minute: settings.morningReminderMinute,
        postedKey: 'azkari_morning_posted',
        id: NotificationService.morningNotificationId,
        title: L.pick('أذكار الصباح', "Morning azkar"),
        label: L.pick('الصبح', "Morning"),
      );
      await check(
        enabled: settings.eveningReminderEnabled,
        hour: settings.eveningReminderHour,
        minute: settings.eveningReminderMinute,
        postedKey: 'azkari_evening_posted',
        id: NotificationService.eveningNotificationId,
        title: L.pick('أذكار المساء', "Evening azkar"),
        label: L.pick('المساء', "Evening"),
      );
    } catch (_) {
      // Catching up is a courtesy; never block the app on it.
    }
  }

  /// One adhan notification per prayer, at the prayer time, on the same alarm
  /// path the reminders use. Only the next occurrence of each prayer is armed,
  /// so tomorrow never overwrites a prayer that is still to come today.
  Future<void> _syncAdhan() async {
    try {
      final settings = await PrayerService.instance.load();
      await NotificationService.instance.syncAdhan(settings);
      await NotificationService.instance.syncApproach(settings);
    } catch (_) {
      // Never let the adhan schedule take the app down on launch.
    }
  }

  /// One ask, on the first launch after install, for the switch ColorOS keeps
  /// closed by default. After that the app does not nag.
  Future<void> _askOnceForBatteryExemption() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('asked_battery_exemption') ?? false) return;
      await prefs.setBool('asked_battery_exemption', true);
      final notifications = NotificationService.instance;
      if (await notifications.batteryExempt() == true) return;
      await notifications.ensureBatteryExemption();
    } catch (_) {
      // Never block the app on a settings screen that may not exist.
    }
  }

  /// Re-applies the saved reminder schedule on every app launch. This is a
  /// pragmatic workaround for Android alarms not always surviving a device
  /// reboot without a dedicated boot-receiver.
  Future<void> _syncReminders(AppSettings settings) async {
    final notifications = NotificationService.instance;
    await notifications.init();
    // Ask on launch, not only from behind a reminder toggle: Android 13+ will
    // not deliver anything until POST_NOTIFICATIONS is granted, and the OS
    // only lists the app under Notifications after it has been asked.
    if (!await notifications.notificationsEnabled()) {
      await notifications.requestPermission();
    }

    // A reminder that never arrives because the system froze the app is worse
    // than not having the switch, so ask for the exemption the first time a
    // reminder is turned on.
    if (settings.morningReminderEnabled || settings.eveningReminderEnabled) {
      await notifications.ensureBatteryExemption();
    }

    if (settings.morningReminderEnabled) {
      await notifications.scheduleMorningReminder(
        settings.morningReminderTime,
        sound: settings.morningSoundEnabled,
      );
    } else {
      await notifications.cancelMorningReminder();
    }

    if (settings.salawatReminderEnabled) {
      await notifications.scheduleSalawatReminder(
        TimeOfDay(hour: settings.salawatReminderHour, minute: settings.salawatReminderMinute),
        settings.salawatTarget,
        sound: settings.salawatSoundEnabled,
      );
    } else {
      await notifications.cancelSalawatReminder();
    }

    if (settings.eveningReminderEnabled) {
      await notifications.scheduleEveningReminder(
        settings.eveningReminderTime,
        sound: settings.eveningSoundEnabled,
      );
    } else {
      await notifications.cancelEveningReminder();
    }
  }

  void _onSettingsChanged(AppSettings settings) {
    Haptics.level = settings.vibrationLevel;
    L.lang = settings.language;
    setState(() => _settings = settings);
  }

  void _onSplashFinished() {
    if (!mounted) return;
    setState(() => _showSplash = false);
  }

  @override
  Widget build(BuildContext context) {
    if (!_settingsLoaded) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        home: const Scaffold(
          body: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    L.lang = _settings.language;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      navigatorKey: _navigatorKey,
      // One arrangement for both languages: left to right, the way the English
      // screen sat. He preferred that grid, so Arabic now flows the same way
      // and only the words change - nothing mirrors when the language does.
      builder: (context, child) => Directionality(
        textDirection: TextDirection.ltr,
        child: child ?? const SizedBox.shrink(),
      ),
      title: L.t('app.name'),
      theme: AppTheme.light(
        fontSize: _settings.fontSize,
        fontWeight: _settings.fontWeight,
        themeColor: _settings.themeColor,
      ),
      darkTheme: AppTheme.dark(
        fontSize: _settings.fontSize,
        fontWeight: _settings.fontWeight,
        themeColor: _settings.themeColor,
      ),
      themeMode: _settings.isDark ? ThemeMode.dark : ThemeMode.light,
      home: _showSplash
          ? SplashScreen(onFinished: _onSplashFinished)
          : _showDashboard
              ? PrayerDashboardScreen(
                  onContinue: () => setState(() => _showDashboard = false),
                  exitOnBack: true,
                )
              : MenuScreen(
                  key: ValueKey(_epoch),
                  settings: _settings,
                  onSettingsChanged: _onSettingsChanged,
                  onBack: () => setState(() => _showDashboard = true),
                ),
    );
  }
}
