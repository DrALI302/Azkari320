import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart' hide XFile;
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_strings.dart';
import '../models/app_settings.dart';
import '../services/haptics.dart';
import '../services/home_widget_service.dart';
import '../services/notification_service.dart';
import '../services/reminder_time.dart';
import '../services/storage_service.dart';
import '../services/tasbeeh_bar_service.dart';
import '../theme/app_theme.dart';
import 'about_screen.dart';
import 'prayer_dashboard_screen.dart';
import '../widgets/import_mode_dialog.dart';
import 'more_screen.dart';

/// A message prefix plus the error text, in the chosen language.
String _failed(String ar, String en, String? err) =>
    '${L.pick(ar, en)}: ${err ?? L.pick('خطأ غير معروف', 'unknown error')}';

/// A segmented-button label that shrinks rather than wrapping onto two lines.
Widget _segmentLabel(BuildContext context, String text) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(text, maxLines: 1),
      ),
    );

class SettingsScreen extends StatefulWidget {
  final AppSettings settings;
  final ValueChanged<AppSettings> onSettingsChanged;

  const SettingsScreen({
    super.key,
    required this.settings,
    required this.onSettingsChanged,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _storage = StorageService.instance;
  late AppSettings _settings;
  bool _isBackupBusy = false;

  /// Only touched when the bar switch actually changes, so an unrelated
  /// setting does not re-post the notification.
  late bool _barWasEnabled;

  @override
  DateTime? _lastWatchdogCheck;
  bool? _batteryExempt;
  int _standbyBucket = -1;

  void initState() {
    super.initState();
    _settings = widget.settings;
    _barWasEnabled = _settings.tasbeehBarEnabled;
    _loadWatchdogCheck();
    _loadArmedNext();
    _loadSystemState();
  }

  /// The two facts that decide whether anything can run in the background on
  /// this phone, stated plainly instead of left for the user to guess.
  Future<void> _loadSystemState() async {
    try {
      final notifications = NotificationService.instance;
      final exempt = await notifications.batteryExempt();
      final bucket = await notifications.standbyBucket();
      if (!mounted) return;
      setState(() {
        _batteryExempt = exempt;
        _standbyBucket = bucket;
      });
    } catch (_) {
      // Leave the line out rather than show a wrong state.
    }
  }

  String _systemStateLine() {
    final exempt = _batteryExempt;
    final exemptText = exempt == null
        ? L.pick('البطارية: غير معروف', "Battery: unknown")
        : (exempt ? L.pick('البطارية: مستثنى ✓', "Battery: exempt ✓") : L.pick('البطارية: مش مستثنى', "Battery: not exempt"));
    final bucketText =
        '${L.pick('المجموعة', 'Bucket')}: ${NotificationService.bucketLabel(_standbyBucket)}';
    return '${L.pick('النظام', 'System')}: $exemptText · $bucketText';
  }

  /// When the WorkManager watchdog last ran, read straight from the shared
  /// preferences the native worker writes. This is the proof that the second
  /// path is alive, without a diagnostics table.
  Future<void> _loadWatchdogCheck() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final ms = prefs.getInt('azkari_last_check');
      if (!mounted) return;
      setState(() {
        _lastWatchdogCheck =
            ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
      });
    } catch (_) {
      // Leaving the line empty is better than a wrong time.
    }
  }

  /// The instant the app handed to the system for the next reminder, read back
  /// from what was stored when it was armed. This is the acceptance test: it
  /// must show the exact time he picked, in local time.
  DateTime? _armedNext;
  int? _armedId;

  Future<void> _loadArmedNext() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      DateTime? best;
      int? bestId;
      for (final id in [1001, 1002]) {
        final raw = prefs.getString('reminder_next_$id');
        if (raw == null) continue;
        final at = DateTime.tryParse(raw);
        if (at == null) continue;
        if (best == null || at.isBefore(best)) {
          best = at;
          bestId = id;
        }
      }
      if (!mounted) return;
      setState(() {
        _armedNext = best;
        _armedId = bestId;
      });
    } catch (_) {
      // Fall back to the computed value below.
    }
  }

  /// The next daily reminder that will actually fire, or null when both
  /// switches are off.
  DateTime? get _nextReminder {
    final now = DateTime.now();
    DateTime? best;
    void consider(bool enabled, int hour, int minute) {
      if (!enabled) return;
      var at = DateTime(now.year, now.month, now.day, hour, minute);
      if (!at.isAfter(now)) at = at.add(const Duration(days: 1));
      if (best == null || at.isBefore(best!)) best = at;
    }

    consider(_settings.morningReminderEnabled, _settings.morningReminderHour,
        _settings.morningReminderMinute);
    consider(_settings.eveningReminderEnabled, _settings.eveningReminderHour,
        _settings.eveningReminderMinute);
    return best;
  }

  String _clock(DateTime at) => formatTime12(at.hour, at.minute);

  String _nextReminderLine() {
    final now = DateTime.now();
    final armed = _armedNext;
    if (armed != null) {
      return armedLine(armed, now,
          which: _armedId == 1001 ? L.pick('الصباح', "Morning") : L.pick('المساء', "Evening"));
    }
    final next = _nextReminder;
    if (next == null) return L.pick('التذكير الجاي: مفيش، المفاتيح مقفولة', "Next reminder: none, the switches are off");
    return armedLine(next, now);
  }

  String _lastCheckLine() {
    final at = _lastWatchdogCheck;
    if (at == null) return L.pick('آخر فحص: لسه ما حصلش', "Last check: not yet");
    final now = DateTime.now();
    final sameDay = at.year == now.year && at.month == now.month && at.day == now.day;
    return sameDay
        ? '${L.pick('آخر فحص', 'Last check')}: ${_clock(at)}'
        : '${L.pick('آخر فحص', 'Last check')}: ${at.day}/${at.month} ${_clock(at)}';
  }

  Future<void> _updateSettings(AppSettings updated) async {
    setState(() => _settings = updated);
    await _storage.saveSettings(updated);
    widget.onSettingsChanged(updated);
    if (updated.tasbeehBarEnabled != _barWasEnabled) {
      _barWasEnabled = updated.tasbeehBarEnabled;
      await TasbeehBarService.apply(updated.tasbeehBarEnabled);
    }
    await HomeWidgetService.refresh();
    await _loadArmedNext();
    await _loadWatchdogCheck();
  }

  String _themeColorLabel(AppThemeColor color) {
    switch (color) {
      case AppThemeColor.green:
        return L.t('colour.green');
      case AppThemeColor.blue:
        return L.t('colour.blue');
      case AppThemeColor.gold:
        return L.t('colour.gold');
    }
  }

  /// Every result and every error is shown in a centred dialog with selectable
  /// text. A snackbar sits under the gesture bar on his phone and gets clipped,
  /// and these messages are the whole point of the button.
  Future<void> _showSnackBar(String message) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(L.pick('ملاحظة', "Note"), style: GoogleFonts.cairo()),
        content: SingleChildScrollView(
          child: SelectableText(
            message,
            style: GoogleFonts.cairo(fontSize: 13.5, height: 1.7),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(L.pick('تمام', "OK"), style: GoogleFonts.cairo()),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleMorningReminder(bool enabled) async {
    if (enabled && !await _ensureNotificationPermission()) return;

    await _updateSettings(_settings.copyWith(morningReminderEnabled: enabled));

    if (enabled) {
      await NotificationService.instance
          .scheduleMorningReminder(_settings.morningReminderTime);
    } else {
      await NotificationService.instance.cancelMorningReminder();
    }
  }

  Future<void> _toggleEveningReminder(bool enabled) async {
    if (enabled && !await _ensureNotificationPermission()) return;

    await _updateSettings(_settings.copyWith(eveningReminderEnabled: enabled));

    if (enabled) {
      await NotificationService.instance
          .scheduleEveningReminder(_settings.eveningReminderTime);
    } else {
      await NotificationService.instance.cancelEveningReminder();
    }
  }


  /// The salawat reminder is a cadence: a start time, an interval and a number
  /// of repeats. Everything that changes any of those goes through here, so the
  /// armed notifications always match the screen.
  Future<void> _syncSalawat() async {
    if (!_settings.salawatReminderEnabled) {
      await NotificationService.instance.cancelSalawatReminder();
      return;
    }
    await NotificationService.instance.scheduleSalawatCadence(
      start: TimeOfDay(
        hour: _settings.salawatReminderHour,
        minute: _settings.salawatReminderMinute,
      ),
      intervalMinutes: _settings.salawatIntervalMinutes,
      repeat: _settings.salawatRepeat,
      target: _settings.salawatTarget,
      sound: _settings.salawatSoundEnabled,
    );
  }

  Future<void> _toggleSalawatReminder(bool enabled) async {
    if (enabled && !await _ensureNotificationPermission()) return;

    await _updateSettings(_settings.copyWith(salawatReminderEnabled: enabled));

    await _syncSalawat();
  }



  /// Asks for the notification permission and explains any refusal, so a
  /// reminder switch never flips on while notifications are actually blocked.
  Future<bool> _ensureNotificationPermission() async {
    final outcome = await NotificationService.instance.requestPermission();
    switch (outcome) {
      case PermissionOutcome.granted:
      case PermissionOutcome.unavailable:
        return true;
      case PermissionOutcome.denied:
        _showSnackBar(L.pick('الإشعارات مرفوضة من إعدادات الجهاز — فعّلها للتطبيق الأول', "Notifications are blocked in the device settings — allow them for the app first"));
        return false;
      case PermissionOutcome.error:
        _showSnackBar(
            _failed('تعذر تهيئة الإشعارات', 'Could not set up notifications', NotificationService.instance.lastError));
        return false;
    }
  }

  /// Fires one notification ~10 seconds from now and reports the real result.
  Future<NotificationDiagnostics>? _diagFuture;

  Widget _diagRow(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Expanded(
              child: Text(label, style: GoogleFonts.cairo(fontSize: 12.5)),
            ),
            Text(value,
                style: GoogleFonts.cairo(
                    fontSize: 12.5, fontWeight: FontWeight.w600)),
          ],
        ),
      );

  Future<void> _testImmediate() async {
    if (!await _ensureNotificationPermission()) return;
    final ok = await NotificationService.instance.showImmediateTest();
    if (ok) {
      _showSnackBar(L.pick('بعتناه — لو مش ظاهر، افتح «حالة الإشعارات على الجهاز»', "Sent — if it does not show, open \"Notification status on this device\""));
    } else {
      _showSnackBar(
          _failed('فشل الإشعار الفوري', 'The immediate notification failed', NotificationService.instance.lastError));
    }
    if (mounted) {
      setState(() => _diagFuture = NotificationService.instance.diagnose());
    }
  }

  String _modeLabel(String mode) {
    switch (mode) {
      case 'alarmClock':
        return L.pick('منبه النظام (alarmClock)', "System alarm (alarmClock)");
      case 'exactAllowWhileIdle':
        return L.pick('دقيق (exactAllowWhileIdle)', "Exact (exactAllowWhileIdle)");
      case 'inexactAllowWhileIdle':
        return L.pick('غير دقيق (inexactAllowWhileIdle) — النظام مش هيضمن الوقت', "Inexact (inexactAllowWhileIdle) — the system will not guarantee the time");
      case 'immediateFallback':
        return L.pick('النظام رفض كل أنماط الجدولة، فبعتناه فورًا بدلها', "The system refused every scheduling mode, so we sent it at once instead");
      default:
        return mode;
    }
  }

  Future<void> _openExactAlarmSettings() async {
    await NotificationService.instance.requestExactPermission();
    if (mounted) {
      setState(() => _diagFuture = NotificationService.instance.diagnose());
    }
  }

  /// A test that involves no alarm at all: a plain in-app timer that calls the
  /// same show() the immediate test uses. If this fires and a scheduled one
  /// does not, the fault is in the alarm delivery, not in the notification.
  Future<void> _timerTest() async {
    _showSnackBar(L.pick('المؤقت شغال، هستنى ٣٠ ثانية وأقولك النتيجة.', "The timer is running; I will wait 30 seconds and tell you the result."));
    Timer(const Duration(seconds: 30), () async {
      final ok = await NotificationService.instance.showImmediateTest();
      if (!mounted) return;
      _showSnackBar(ok
          ? L.pick(
              'المؤقت اشتغل بعد ٣٠ ثانية وبعت الإشعار. لو ده وصل ومفيش تنبيه مجدول وصلك، المشكلة في تسليم الألارم من النظام مش في التطبيق.',
              'The timer fired after 30 seconds and sent the notification. If it arrived but no scheduled alert did, the problem is the system delivering alarms, not the app.')
          : _failed('المؤقت اشتغل بس الإشعار فشل', 'The timer fired but the notification failed', NotificationService.instance.lastError));
    });
  }

  Future<void> _hardTest() async {
    await NotificationService.instance.requestPermission();
    final results = await NotificationService.instance.runHardFallbackTest();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(L.pick('نتيجة الاختبار القوي', "Result of the strong test"), style: GoogleFonts.cairo()),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final r in results)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(r, style: GoogleFonts.cairo(fontSize: 12.5)),
                ),
              const SizedBox(height: 10),
              Text(
                L.pick(
                    'لو كل السطور «اتبعت» ومفيش حاجة ظهرت، يبقى النظام نفسه واقف الإشعارات للتطبيق — افتح «إعدادات إشعارات أذكاري» من تحت واسمح بها.',
                    'If every line says sent and nothing showed, the system itself is blocking notifications for the app — open "Azkari notification settings" below and allow them.'),
                style: GoogleFonts.cairo(fontSize: 11.5, height: 1.6),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(L.pick('تمام', "OK"), style: GoogleFonts.cairo()),
          ),
        ],
      ),
    );
    if (mounted) {
      setState(() => _diagFuture = NotificationService.instance.diagnose());
    }
  }

  Future<void> _openNotificationSettings() async {
    final ok = await NotificationService.instance.openNotificationSettings();
    if (!ok) {
      _showSnackBar(L.pick('مقدرناش نفتح إعدادات الإشعارات، افتحها من إعدادات النظام', "Could not open the notification settings; open them from the system settings"));
    }
  }

  Future<void> _recreateChannel() async {
    await NotificationService.instance.recreateChannel();
    _showSnackBar(L.pick('اتعملت قناة جديدة — جرّب «إشعار فوري»', "A new channel was created — try \"Immediate notification\""));
    if (mounted) {
      setState(() => _diagFuture = NotificationService.instance.diagnose());
    }
  }

  Future<void> _testNotification() async {
    if (!await _ensureNotificationPermission()) return;
    if (!await NotificationService.instance.canScheduleExact()) {
      await NotificationService.instance.requestExactPermission();
    }
    final ok = await NotificationService.instance.showTestNotification();
    if (ok) {
      final mode = NotificationService.instance.lastScheduleMode;
      final noReminder = !_settings.morningReminderEnabled &&
          !_settings.eveningReminderEnabled;
      _showSnackBar([
        mode == null
            ? L.pick('اتظبط التنبيه، بس من غير ما نعرف النمط', "The alert was set, but the mode could not be read")
            : '${L.pick('اتظبط بنمط', 'Set with mode')}: ${_modeLabel(mode)} — ${L.pick('المفروض يوصلك خلال ١٠ ثواني', 'it should arrive within 10 seconds')}',
        if (noReminder)
          L.pick(
              'التنبيه التجريبي شغال، بس مفيش تذكير يومي متسجل — شغّل مفتاح الصباح أو المساء.',
              'The test alert works, but no daily reminder is registered — turn on the morning or evening switch.'),
      ].join('\n\n'));
      if (mounted) {
        setState(() => _diagFuture = NotificationService.instance.diagnose());
      }
      return;
    }
    final immediate = await NotificationService.instance.showImmediateTest();
    if (immediate) {
      _showSnackBar(L.pick('المسار المجدول فشل، بس بعتنا إشعار فوري بدله', "The scheduled route failed, so an immediate notification went instead"));
    } else {
      _showSnackBar(
          _failed('تعذر جدولة التنبيه', 'Could not schedule the alert', NotificationService.instance.lastError));
    }
  }

  Future<void> _pickMorningTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _settings.morningReminderTime,
    );
    if (picked == null) return;

    if (_settings.morningReminderEnabled) {
      await NotificationService.instance.scheduleMorningReminder(picked);
    }

    await _updateSettings(_settings.copyWith(
      morningReminderHour: picked.hour,
      morningReminderMinute: picked.minute,
    ));
  }

  Future<void> _pickEveningTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _settings.eveningReminderTime,
    );
    if (picked == null) return;

    if (_settings.eveningReminderEnabled) {
      await NotificationService.instance.scheduleEveningReminder(picked);
    }

    await _updateSettings(_settings.copyWith(
      eveningReminderHour: picked.hour,
      eveningReminderMinute: picked.minute,
    ));
  }

  /// The same 12-hour form the picker and the read-back line use, so a time
  /// cannot be shown two different ways on one screen.
  String _formatTime(TimeOfDay time) => formatTime12(time.hour, time.minute);

  /// Package id used for the Play listing (must match applicationId).
  static const _packageId = 'com.drali302.azkari';

  Future<void> _openStoreListing() async {
    final market = Uri.parse('market://details?id=$_packageId');
    final web = Uri.parse(
        'https://play.google.com/store/apps/details?id=$_packageId');
    try {
      if (await launchUrl(market, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // No Play Store app (or no listing yet): fall through to the web page.
    }
    try {
      await launchUrl(web, mode: LaunchMode.externalApplication);
    } catch (_) {
      // Nothing opened; the app has no browser either.
    }
  }

  Future<void> _exportBackup() async {
    setState(() => _isBackupBusy = true);
    try {
      final json = await _storage.exportBackupJson();
      final dir = await getTemporaryDirectory();
      final stamp = DateTime.now()
          .toIso8601String()
          .replaceAll(':', '-')
          .split('.')
          .first;
      final file = File('${dir.path}/azkari_backup_$stamp.json');
      await file.writeAsString(json, encoding: utf8);

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/json')],
          text: L.pick('نسخة احتياطية من تطبيق أذكاري', "Azkari backup"),
        ),
      );
    } catch (_) {
      _showSnackBar(L.pick('تعذر إنشاء النسخة الاحتياطية', "Could not create the backup"));
    } finally {
      if (mounted) setState(() => _isBackupBusy = false);
    }
  }

  Future<void> _importBackup() async {
    const typeGroup = XTypeGroup(
      label: 'JSON',
      extensions: <String>['json'],
      mimeTypes: <String>['application/json'],
    );
    final XFile? picked =
        await openFile(acceptedTypeGroups: <XTypeGroup>[typeGroup]);
    if (picked == null || !mounted) return;

    String? content;
    try {
      content = await picked.readAsString();
    } catch (_) {
      content = null;
    }
    if (content == null || !mounted) {
      _showSnackBar(L.pick('تعذر قراءة الملف', "Could not read the file"));
      return;
    }

    final mode = await showImportModeDialog(context: context);
    if (mode == null || !mounted) return;

    setState(() => _isBackupBusy = true);
    try {
      final importResult = await _storage.importBackupJson(
        content,
        merge: mode == ImportMode.merge,
      );

      if (importResult.settingsRestored) {
        final restored = await _storage.loadSettings();
        setState(() => _settings = restored);
        widget.onSettingsChanged(restored);
      }

      if (!mounted) return;
      _showSnackBar(
        importResult.replaced
            ? '${L.pick('تم استبدال البيانات بـ', 'Data replaced with')} ${importResult.sectionsAdded} ${L.pick('قسم', 'sections')}'
            : '${L.pick('تمت إضافة', 'Added')} ${importResult.sectionsAdded} ${L.pick('قسم و', 'sections and')} '
                '${importResult.azkarAdded} ${L.pick('ذكر جديد', 'new entries')}',
      );
    } on BackupFormatException catch (e) {
      _showSnackBar(e.message);
    } catch (_) {
      _showSnackBar(L.pick('تعذر استيراد النسخة الاحتياطية', "Could not import the backup"));
    } finally {
      if (mounted) setState(() => _isBackupBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(L.t('settings.title')),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          32 + MediaQuery.of(context).viewPadding.bottom,
        ),
        children: [
          const SizedBox(height: 18),
          _SectionHeader(title: L.t('settings.language')),
          Card(
            child: Column(
              children: [
                for (final lang in AppLanguage.values)
                  ListTile(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
                    title: Text(
                      lang.label,
                      style: GoogleFonts.cairo(
                        fontSize: 15,
                        fontWeight: _settings.language == lang
                            ? FontWeight.w700
                            : FontWeight.w400,
                      ),
                    ),
                    trailing: _settings.language == lang
                        ? Icon(Icons.check_circle_rounded,
                            color: theme.colorScheme.primary)
                        : null,
                    onTap: () async {
                      L.lang = lang;
                      await _updateSettings(
                          _settings.copyWith(language: lang));
                      if (mounted) setState(() {});
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _SectionHeader(title: L.t('settings.appearance')),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.format_size, color: theme.colorScheme.primary),
                      const SizedBox(width: 12),
                      Text(
                        L.t('settings.fontSize'),
                        style: GoogleFonts.cairo(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${_settings.fontSize.round()}',
                        style: GoogleFonts.cairo(
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: _settings.fontSize,
                    min: 14,
                    max: 28,
                    divisions: 14,
                    label: '${_settings.fontSize.round()}',
                    onChanged: (value) =>
                        _updateSettings(_settings.copyWith(fontSize: value)),
                  ),
                  Text(
                    'اللَّهُ لَا إِلَٰهَ إِلَّا هُوَ',
                    textAlign: _settings.textAlign,
                    style: GoogleFonts.amiri(
                      fontSize: _settings.fontSize,
                      fontWeight: _settings.fontWeight,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.format_bold, color: theme.colorScheme.primary),
                      const SizedBox(width: 12),
                      Text(
                        L.pick('سُمك الخط', "Font weight"),
                        style: GoogleFonts.cairo(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SegmentedButton<FontWeight>(
                    segments: [
                      ButtonSegment(
                        value: FontWeight.w400,
                        label: _segmentLabel(context, L.pick('خفيف', "Light")),
                      ),
                      ButtonSegment(
                        value: FontWeight.w400,
                        label: _segmentLabel(context, L.pick('عادي', "Regular")),
                      ),
                      ButtonSegment(
                        value: FontWeight.w600,
                        label: _segmentLabel(context, L.pick('متوسط', "Medium")),
                      ),
                      ButtonSegment(
                        value: FontWeight.w700,
                        label: _segmentLabel(context, L.pick('عريض', "Bold")),
                      ),
                    ],
                    selected: {_settings.fontWeight},
                    onSelectionChanged: (selection) => _updateSettings(
                      _settings.copyWith(fontWeight: selection.first),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.palette_outlined,
                          color: theme.colorScheme.primary),
                      const SizedBox(width: 12),
                      Text(
                        L.pick('لون التطبيق', "App colour"),
                        style: GoogleFonts.cairo(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: AppThemeColor.values.map((color) {
                      final isSelected = _settings.themeColor == color;
                      return Expanded(
                        child: GestureDetector(
                          onTap: () => _updateSettings(
                            _settings.copyWith(themeColor: color),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Column(
                              children: [
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: themeAccentColor(color),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: isSelected
                                          ? theme.colorScheme.onSurface
                                          : Colors.transparent,
                                      width: 2.5,
                                    ),
                                  ),
                                  child: isSelected
                                      ? const Icon(Icons.check,
                                          color: Colors.white, size: 20)
                                      : null,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _themeColorLabel(color),
                                  style: GoogleFonts.cairo(fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.format_align_right,
                          color: theme.colorScheme.primary),
                      const SizedBox(width: 12),
                      Text(
                        L.t('settings.align'),
                        style: GoogleFonts.cairo(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SegmentedButton<TextAlign>(
                    segments: [
                      ButtonSegment(
                        value: TextAlign.right,
                        icon: Icon(Icons.format_align_right),
                        label: _segmentLabel(context, L.pick('يمين', "Right")),
                      ),
                      ButtonSegment(
                        value: TextAlign.center,
                        icon: Icon(Icons.format_align_center),
                        label: _segmentLabel(context, L.pick('وسط', "Centre")),
                      ),
                      ButtonSegment(
                        value: TextAlign.left,
                        icon: Icon(Icons.format_align_left),
                        label: _segmentLabel(context, L.pick('يسار', "Left")),
                      ),
                    ],
                    selected: {_settings.textAlign},
                    onSelectionChanged: (selection) => _updateSettings(
                      _settings.copyWith(textAlign: selection.first),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: SwitchListTile(
              secondary: Icon(Icons.dark_mode, color: theme.colorScheme.primary),
              title: Text(L.t('settings.darkMode2'), style: GoogleFonts.cairo()),
              subtitle: Text(
                L.pick('تبديل بين الوضع الفاتح والداكن', "Switch between light and dark"),
                style: GoogleFonts.cairo(fontSize: 12),
              ),
              value: _settings.isDark,
              onChanged: (value) =>
                  _updateSettings(_settings.copyWith(isDark: value)),
            ),
          ),
          const SizedBox(height: 24),
          _SectionHeader(title: L.t('settings.sectionAzkar')),
          Card(
            child: SwitchListTile(
              secondary:
                  Icon(Icons.visibility_off, color: theme.colorScheme.primary),
              title: Text(L.t('settings.hideCompleted'), style: GoogleFonts.cairo()),
              subtitle: Text(
                L.pick('إخفاء الذكر تلقائياً عند وصول العداد إلى صفر', "Hide an entry automatically when its counter reaches zero"),
                style: GoogleFonts.cairo(fontSize: 12),
              ),
              value: _settings.hideCompleted,
              onChanged: (value) =>
                  _updateSettings(_settings.copyWith(hideCompleted: value)),
            ),
          ),
          const SizedBox(height: 24),
          Card(
            child: ListTile(
              leading:
                  Icon(Icons.mosque_outlined, color: theme.colorScheme.primary),
              title: Text(L.t('settings.prayerAndDate'), style: GoogleFonts.cairo()),
              subtitle: Text(
                L.pick('المواقيت والعد التنازلي والتحكم اليدوي', "Prayer times, the countdown and manual control"),
                style: GoogleFonts.cairo(fontSize: 12),
              ),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (ctx) => PrayerDashboardScreen(
                    continueLabel: L.pick('رجوع', "Back"),
                    onContinue: () => Navigator.pop(ctx),
                  ),
                ),
              ),
            ),
          ),
          _SectionHeader(title: L.t('settings.sectionCounters')),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: Icon(Icons.event_repeat_rounded,
                      color: theme.colorScheme.primary),
                  title: Text(L.t('settings.dailyReset'), style: GoogleFonts.cairo()),
                  subtitle: Text(
                    L.pick('ترجع كل عدادات الأذكار لأولها مع بداية كل يوم جديد', "Every azkar counter goes back to the start at the beginning of each new day"),
                    style: GoogleFonts.cairo(fontSize: 12),
                  ),
                  value: _settings.dailyResetEnabled,
                  onChanged: (value) => _updateSettings(
                    _settings.copyWith(dailyResetEnabled: value),
                  ),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: Icon(Icons.notifications_active_outlined,
                      color: theme.colorScheme.primary),
                  title: Text(L.pick('العدّاد في شريط الإشعارات', "The counter in the notification bar"),
                      style: GoogleFonts.cairo()),
                  subtitle: Text(
                    L.pick(
                        'سبّح وأنت في أي تطبيق تاني، من غير ما تفتح أذكاري',
                        "Count from any other app, without opening Azkari"),
                    style: GoogleFonts.cairo(fontSize: 12),
                  ),
                  value: _settings.tasbeehBarEnabled,
                  onChanged: (value) => _updateSettings(
                    _settings.copyWith(tasbeehBarEnabled: value),
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.vibration,
                              color: theme.colorScheme.primary),
                          const SizedBox(width: 12),
                          Text(L.pick('اهتزاز الضغطة', "Tap vibration"), style: GoogleFonts.cairo()),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SegmentedButton<int>(
                        segments: [
                          ButtonSegment(value: 0, label: Text(L.pick('إيقاف', "Off"))),
                          ButtonSegment(value: 1, label: Text(L.pick('خفيف', "Light"))),
                          ButtonSegment(value: 2, label: Text(L.pick('متوسط', "Medium"))),
                          ButtonSegment(value: 3, label: Text(L.pick('قوي', "Strong"))),
                        ],
                        selected: {_settings.vibrationLevel},
                        onSelectionChanged: (selection) {
                          Haptics.level = selection.first;
                          Haptics.tap();
                          _updateSettings(_settings.copyWith(
                              vibrationLevel: selection.first));
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _SectionHeader(title: L.t('settings.sectionReminders')),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary:
                      Icon(Icons.wb_sunny_outlined, color: theme.colorScheme.primary),
                  title: Text(L.t('settings.morningReminder'), style: GoogleFonts.cairo()),
                  subtitle: Text(
                    _settings.morningReminderEnabled
                        ? '${L.pick('يومياً الساعة', 'Daily at')} ${_clock(DateTime(2000, 1, 1, _settings.morningReminderHour, _settings.morningReminderMinute))}'
                        : L.pick('غير مفعّل', "Not on"),
                    style: GoogleFonts.cairo(fontSize: 12),
                  ),
                  value: _settings.morningReminderEnabled,
                  onChanged: _toggleMorningReminder,
                ),
                if (_settings.morningReminderEnabled)
                  SwitchListTile(
                    contentPadding: const EdgeInsets.only(right: 16, left: 16),
                    secondary: const SizedBox(width: 24),
                    title: Text(L.t('settings.sound'),
                        style: GoogleFonts.cairo(fontSize: 13)),
                    value: _settings.morningSoundEnabled,
                    onChanged: (v) async {
                      await _updateSettings(
                          _settings.copyWith(morningSoundEnabled: v));
                      if (_settings.morningReminderEnabled) {
                        await NotificationService.instance
                            .scheduleMorningReminder(
                          _settings.morningReminderTime,
                          sound: v,
                        );
                      }
                    },
                  ),
                if (_settings.morningReminderEnabled)
                  ListTile(
                    contentPadding:
                        const EdgeInsets.only(right: 16, left: 16, bottom: 8),
                    leading: const SizedBox(width: 24),
                    title: Text(L.t('settings.reminderTime'), style: GoogleFonts.cairo(fontSize: 13)),
                    trailing: TextButton(
                      onPressed: _pickMorningTime,
                      child: Text(_formatTime(_settings.morningReminderTime)),
                    ),
                  ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: Icon(Icons.nights_stay_outlined,
                      color: theme.colorScheme.primary),
                  title: Text(L.t('settings.eveningReminder'), style: GoogleFonts.cairo()),
                  subtitle: Text(
                    _settings.eveningReminderEnabled
                        ? '${L.pick('يومياً الساعة', 'Daily at')} ${_clock(DateTime(2000, 1, 1, _settings.eveningReminderHour, _settings.eveningReminderMinute))}'
                        : L.pick('غير مفعّل', "Not on"),
                    style: GoogleFonts.cairo(fontSize: 12),
                  ),
                  value: _settings.eveningReminderEnabled,
                  onChanged: _toggleEveningReminder,
                ),
                if (_settings.eveningReminderEnabled)
                  SwitchListTile(
                    contentPadding: const EdgeInsets.only(right: 16, left: 16),
                    secondary: const SizedBox(width: 24),
                    title: Text(L.t('settings.sound'),
                        style: GoogleFonts.cairo(fontSize: 13)),
                    value: _settings.eveningSoundEnabled,
                    onChanged: (v) async {
                      await _updateSettings(
                          _settings.copyWith(eveningSoundEnabled: v));
                      if (_settings.eveningReminderEnabled) {
                        await NotificationService.instance
                            .scheduleEveningReminder(
                          _settings.eveningReminderTime,
                          sound: v,
                        );
                      }
                    },
                  ),
                if (_settings.eveningReminderEnabled)
                  ListTile(
                    contentPadding:
                        const EdgeInsets.only(right: 16, left: 16, bottom: 8),
                    leading: const SizedBox(width: 24),
                    title: Text(L.t('settings.reminderTime'), style: GoogleFonts.cairo(fontSize: 13)),
                    trailing: TextButton(
                      onPressed: _pickEveningTime,
                      child: Text(_formatTime(_settings.eveningReminderTime)),
                    ),
                  ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: Icon(Icons.favorite_rounded,
                      color: theme.colorScheme.primary),
                  title: Text(L.t('settings.salawatReminder'),
                      style: GoogleFonts.cairo()),
                  subtitle: Text(
                    _settings.salawatReminderEnabled
                        ? '${L.pick('كل', 'Every')} ${_settings.salawatIntervalMinutes} ${L.pick('دقيقة', 'minutes')} · '
                            '${_settings.salawatRepeat} ${L.pick('مرات', 'times')} · '
                            '${_settings.salawatTarget} ${L.pick('مرة في كل تنبيه', 'per alert')}'
                        : L.pick('غير مفعّل', "Not on"),
                    style: GoogleFonts.cairo(fontSize: 12),
                  ),
                  value: _settings.salawatReminderEnabled,
                  onChanged: _toggleSalawatReminder,
                ),
                if (_settings.salawatReminderEnabled)
                  SwitchListTile(
                    contentPadding: const EdgeInsets.only(right: 16, left: 16),
                    secondary: const SizedBox(width: 24),
                    title: Text(L.t('settings.sound'),
                        style: GoogleFonts.cairo(fontSize: 13)),
                    value: _settings.salawatSoundEnabled,
                    onChanged: (v) async {
                      await _updateSettings(
                          _settings.copyWith(salawatSoundEnabled: v));
                      await _syncSalawat();
                    },
                  ),
                if (_settings.salawatReminderEnabled) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(L.pick('كل قد إيه؟', "How often?"),
                            style: GoogleFonts.cairo(fontSize: 13)),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final minutes in [15, 30, 60, 120])
                              ChoiceChip(
                                label: Text(
                                  minutes < 60
                                      ? '$minutes ${L.pick('دقيقة', 'minutes')}'
                                      : '${minutes ~/ 60} ${L.pick('ساعة', 'hours')}',
                                  style: GoogleFonts.cairo(fontSize: 12.5),
                                ),
                                selected:
                                    _settings.salawatIntervalMinutes == minutes,
                                onSelected: (_) async {
                                  await _updateSettings(_settings.copyWith(
                                      salawatIntervalMinutes: minutes));
                                  await _syncSalawat();
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: Text(L.pick('عدد التكرارات', "Number of repeats"),
                                  style: GoogleFonts.cairo(fontSize: 13)),
                            ),
                            IconButton(
                              onPressed: _settings.salawatRepeat <= 1
                                  ? null
                                  : () async {
                                      await _updateSettings(
                                          _settings.copyWith(
                                              salawatRepeat:
                                                  _settings.salawatRepeat - 1));
                                      await _syncSalawat();
                                    },
                              icon: const Icon(Icons.remove_circle_outline),
                            ),
                            Text('${_settings.salawatRepeat}',
                                style: GoogleFonts.cairo(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700)),
                            IconButton(
                              onPressed: _settings.salawatRepeat >= 12
                                  ? null
                                  : () async {
                                      await _updateSettings(
                                          _settings.copyWith(
                                              salawatRepeat:
                                                  _settings.salawatRepeat + 1));
                                      await _syncSalawat();
                                    },
                              icon: const Icon(Icons.add_circle_outline),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                ],
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _lastCheckLine(),
                        style: GoogleFonts.cairo(
                          fontSize: 12,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _nextReminderLine(),
                        style: GoogleFonts.cairo(
                          fontSize: 12,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _systemStateLine(),
                        style: GoogleFonts.cairo(
                          fontSize: 12,
                          color: _batteryExempt == false
                              ? theme.colorScheme.error
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (_batteryExempt == false)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: () async {
                              await NotificationService.instance
                                  .ensureBatteryExemption();
                              await _loadSystemState();
                            },
                            icon: const Icon(Icons.battery_saver_rounded,
                                size: 18),
                            label: Text(L.pick('اسمح بالتشغيل بدون قيود', "Allow unrestricted running"),
                                style: GoogleFonts.cairo(fontSize: 12.5)),
                          ),
                        ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.schedule_rounded,
                      color: theme.colorScheme.primary),
                  title: Text(L.pick('إشعار بعد ١٠ ثواني', "A notification in 10 seconds"),
                      style: GoogleFonts.cairo()),
                  subtitle: Text(
                    L.pick('بيختبر مسار التنبيه المجدول (الألارم)', "Tests the scheduled alert route (the alarm)"),
                    style: GoogleFonts.cairo(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: _testNotification,
                ),
                const Divider(height: 1),
                ExpansionTile(
                  leading: Icon(Icons.help_outline_rounded,
                      color: theme.colorScheme.primary),
                  title: Text(L.pick('المشكلة مستمرة؟', "Still not working?"),
                      style: GoogleFonts.cairo()),
                  subtitle: Text(
                    L.pick('الفحوصات التفصيلية وإعدادات النظام', "The detailed checks and the system settings"),
                    style: GoogleFonts.cairo(fontSize: 12),
                  ),
                  childrenPadding:
                      const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  onExpansionChanged: (open) {
                    if (open) {
                      setState(() => _diagFuture =
                          NotificationService.instance.diagnose());
                    }
                  },
                  children: [
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.bolt_rounded,
                      color: theme.colorScheme.primary),
                  title: Text(L.pick('إشعار فوري', "Immediate notification"), style: GoogleFonts.cairo()),
                  subtitle: Text(
                    L.pick('بيختبر إذن الإشعارات والقناة على طول', "Tests the notification permission and the channel straight away"),
                    style: GoogleFonts.cairo(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: _testImmediate,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.timer_rounded,
                      color: theme.colorScheme.primary),
                  title: Text(L.pick('اختبار المؤقت الداخلي (٣٠ ثانية)', "In-app timer test (30 seconds)"),
                      style: GoogleFonts.cairo()),
                  subtitle: Text(
                    L.pick('مؤقت جوه التطبيق من غير أي ألارم — بيقولك هل إرسال الإشعار نفسه شغال', "An in-app timer with no alarm at all — it says whether sending the notification itself works"),
                    style: GoogleFonts.cairo(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: _timerTest,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.bolt_rounded,
                      color: theme.colorScheme.primary),
                  title: Text(L.pick('اختبار قوي (قنوات جديدة)', "Strong test (new channels)"),
                      style: GoogleFonts.cairo()),
                  subtitle: Text(
                    L.pick('بيبعت على قناتين جديدتين لحظيًا + القناة الأساسية، ويقولك كل واحدة اتبعتت ولا لأ', "Sends on two new channels at once plus the main channel, and says whether each one went out"),
                    style: GoogleFonts.cairo(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: _hardTest,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.notifications_active_rounded,
                      color: theme.colorScheme.primary),
                  title: Text(L.pick('إعدادات إشعارات أذكاري', "Azkari notification settings"),
                      style: GoogleFonts.cairo()),
                  subtitle: Text(
                    L.pick('تفتح شاشة إشعارات التطبيق في النظام مباشرة', "Opens the app notification screen in the system directly"),
                    style: GoogleFonts.cairo(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: _openNotificationSettings,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.cleaning_services_rounded,
                      color: theme.colorScheme.primary),
                  title: Text(L.pick('إعادة إنشاء قناة الإشعارات', "Recreate the notification channel"),
                      style: GoogleFonts.cairo()),
                  subtitle: Text(
                    L.pick('لو القناة متقفلة من النظام، بنعمل واحدة جديدة بنفس الاسم', "If the system has blocked the channel, a new one is made with the same name"),
                    style: GoogleFonts.cairo(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: _recreateChannel,
                ),
                    FutureBuilder<NotificationDiagnostics>(
                      future: _diagFuture,
                      builder: (context, snapshot) {
                        final d = snapshot.data;
                        if (d == null) {
                          return const Padding(
                            padding: EdgeInsets.all(12),
                            child: Center(
                                child: SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2))),
                          );
                        }
                        String yn(bool v) => v ? L.pick('نعم', "Yes") : L.pick('لا', "No");
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 8, bottom: 4),
                              child: Text(L.pick('حالة الإشعارات على الجهاز', "Notification status on this device"),
                                  style: GoogleFonts.cairo(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700)),
                            ),
                            _diagRow(L.pick('تهيئة الإشعارات', "Notifications set up"), yn(d.initialized)),
                            _diagRow(L.pick('إذن الإشعارات (POST_NOTIFICATIONS)', "Notification permission (POST_NOTIFICATIONS)"),
                                yn(d.notificationsEnabled)),
                            _diagRow(
                                L.pick('النظام بيقول الإشعارات مفتوحة', "The system says notifications are on"),
                                d.osEnabled == null
                                    ? L.pick('غير معروف', "Unknown")
                                    : (d.osEnabled! ? L.pick('نعم', "Yes") : L.pick('لا', "No"))),
                            _diagRow(
                                L.pick('مصدر التثبيت', "Install source"),
                                d.installer == null
                                    ? L.pick('غير معروف', "Unknown")
                                    : (d.installer == 'com.android.vending'
                                        ? L.pick('جوجل بلاي', "Google Play")
                                        : (d.installer == 'unknown'
                                            ? L.pick('غير معروف (تثبيت يدوي)', "Unknown (manual install)")
                                            : d.installer!))),
                            _diagRow(L.pick('قناة الإشعارات موجودة', "The notification channel exists"),
                                yn(d.channelExists)),
                            _diagRow(L.pick('القناة متقفلة', "The channel is blocked"),
                                d.channelBlocked ? L.pick('نعم', "Yes") : L.pick('لا', "No")),
                            _diagRow(L.pick('أهمية القناة', "Channel importance"),
                                d.channelImportance ?? L.pick('غير معروفة', "Unknown")),
                            _diagRow(L.pick('التنبيهات الدقيقة مسموحة', "Exact alarms allowed"),
                                yn(d.exactAllowed)),
                            _diagRow(L.pick('نمط آخر تنبيه مجدول', "Mode of the last scheduled alert"),
                                d.lastScheduleMode == null
                                    ? L.pick('لسه ما اتجدولش', "Not scheduled yet")
                                    : _modeLabel(d.lastScheduleMode!)),
                            _diagRow(L.pick('أيقونة احتياطية', "Fallback icon"),
                                d.usingFallbackIcon ? L.pick('نعم', "Yes") : L.pick('لا', "No")),
                            _diagRow(
                                L.pick('مستثنى من توفير البطارية', "Exempt from battery saving"),
                                d.batteryExempt == null
                                    ? L.pick('غير معروف', "Unknown")
                                    : (d.batteryExempt! ? L.pick('نعم', "Yes") : L.pick('لا', "No"))),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: _openExactAlarmSettings,
                                icon: const Icon(Icons.alarm_rounded,
                                    size: 18),
                                label: Text(L.pick('اسمح بالمنبهات والتذكيرات', "Allow alarms and reminders"),
                                    style: GoogleFonts.cairo(fontSize: 12.5)),
                              ),
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: _openNotificationSettings,
                                icon: const Icon(Icons.notifications_rounded,
                                    size: 18),
                                label: Text(L.pick('افتح إعدادات إشعارات أذكاري', "Open Azkari notification settings"),
                                    style: GoogleFonts.cairo(fontSize: 12.5)),
                              ),
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: () => NotificationService.instance
                                    .openBatterySettings(),
                                icon: const Icon(Icons.battery_saver_rounded,
                                    size: 18),
                                label: Text(L.pick('اسمح بالتشغيل بدون قيود', "Allow unrestricted running"),
                                    style: GoogleFonts.cairo(fontSize: 12.5)),
                              ),
                            ),
                            if (d.lastError != null)
                              _diagRow(L.pick('آخر خطأ', "Last error"), d.lastError!),
                            const SizedBox(height: 8),
                            Text(
                              L.pick(
                                  'على أوبو (ColorOS) لازم كمان:\n'
                                  '١) الإعدادات ← التطبيقات ← أذكاري ← الإشعارات (اسمح بها)\n'
                                  '٢) الإعدادات ← التطبيقات ← أذكاري ← المنبهات والتذكيرات (اسمح) — من غيرها النظام بيأجل التنبيه\n'
                                  '٣) الإعدادات ← التطبيقات ← أذكاري ← التشغيل التلقائي (اسمح)\n'
                                  '٤) الإعدادات ← البطارية ← أذكاري ← السماح بالنشاط في الخلفية بدون قيود',
                                  'On Oppo (ColorOS) you also need:\n'
                                  '1) Settings → Apps → Azkari → Notifications (allow)\n'
                                  '2) Settings → Apps → Azkari → Alarms and reminders (allow) — without it the system delays the alert\n'
                                  '3) Settings → Apps → Azkari → Auto-start (allow)\n'
                                  '4) Settings → Battery → Azkari → Allow background activity without limits'),
                              style: GoogleFonts.cairo(
                                  fontSize: 11.5, height: 1.6),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _BannerRow(
            title: L.pick('المزيد', "More"),
            icon: Icons.grid_view_rounded,
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (_) => MoreScreen(
                  settings: widget.settings,
                  onSettingsChanged: widget.onSettingsChanged,
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          _SectionHeader(title: L.t('settings.sectionBackup')),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.upload_rounded,
                      color: theme.colorScheme.primary),
                  title: Text(L.pick('تصدير نسخة احتياطية', "Export a backup"), style: GoogleFonts.cairo()),
                  subtitle: Text(
                    L.pick('حفظ جميع الأقسام والأذكار والإعدادات في ملف JSON', "Save every section, azkar entry and setting to a JSON file"),
                    style: GoogleFonts.cairo(fontSize: 12),
                  ),
                  trailing: _isBackupBusy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.chevron_left),
                  onTap: _isBackupBusy ? null : _exportBackup,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.download_rounded,
                      color: theme.colorScheme.primary),
                  title: Text(L.pick('استيراد نسخة احتياطية', "Import a backup"), style: GoogleFonts.cairo()),
                  subtitle: Text(
                    L.pick('استعادة البيانات من ملف نسخة احتياطية (دمج أو استبدال)', "Restore the data from a backup file (merge or replace)"),
                    style: GoogleFonts.cairo(fontSize: 12),
                  ),
                  trailing: _isBackupBusy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.chevron_left),
                  onTap: _isBackupBusy ? null : _importBackup,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Card(
            color: theme.colorScheme.primaryContainer.withValues(alpha: 0.35),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(Icons.info_outline,
                      color: theme.colorScheme.onPrimaryContainer),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      L.pick('يتم حفظ جميع الإعدادات تلقائياً على جهازك.', "Every setting is saved on your device automatically."),
                      style: GoogleFonts.cairo(
                        fontSize: 13,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          Card(
            child: ListTile(
              leading: Icon(Icons.info_outline_rounded,
                  color: theme.colorScheme.primary),
              title: Text(L.pick('عن التطبيق وسياسة الخصوصية', "About the app and the privacy policy"),
                  style: GoogleFonts.cairo()),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => Navigator.push<void>(
                context,
                MaterialPageRoute(builder: (_) => const AboutScreen()),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Card(
            child: ListTile(
              leading: Icon(Icons.star_rate_rounded,
                  color: theme.colorScheme.primary),
              title: Text(L.pick('قيّم التطبيق', "Rate the app"), style: GoogleFonts.cairo()),
              subtitle: Text(
                L.pick('لو عجبك التطبيق، قيّمه على جوجل بلاي', "If you like the app, rate it on Google Play"),
                style: GoogleFonts.cairo(fontSize: 12),
              ),
              trailing: const Icon(Icons.chevron_left),
              onTap: _openStoreListing,
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, right: 4),
      child: Text(
        title,
        style: GoogleFonts.cairo(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}

/// A solid terracotta banner row, like the ones he pointed at: a bell or a grid,
/// the word, and nothing else.
class _BannerRow extends StatelessWidget {
  final String title;
  final IconData icon;
  final VoidCallback onTap;

  const _BannerRow({
    required this.title,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.primary,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Icon(icon, color: Colors.white, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.cairo(
                    color: Colors.white,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Icon(Icons.chevron_left_rounded, color: Colors.white),
            ],
          ),
        ),
      ),
    );
  }
}

