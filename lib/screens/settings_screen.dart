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

import '../models/app_settings.dart';
import '../services/haptics.dart';
import '../services/notification_service.dart';
import '../services/reminder_time.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import 'about_screen.dart';
import 'prayer_dashboard_screen.dart';
import '../widgets/import_mode_dialog.dart';
import 'adhan_sound_screen.dart';
import 'approach_screen.dart';
import 'more_screen.dart';
import 'prayer_settings_screen.dart';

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

  @override
  DateTime? _lastWatchdogCheck;
  bool? _batteryExempt;
  int _standbyBucket = -1;

  void initState() {
    super.initState();
    _settings = widget.settings;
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
        ? 'البطارية: غير معروف'
        : (exempt ? 'البطارية: مستثنى ✓' : 'البطارية: مش مستثنى');
    final bucketText =
        'المجموعة: ${NotificationService.bucketLabel(_standbyBucket)}';
    return 'النظام: $exemptText · $bucketText';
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
          which: _armedId == 1001 ? 'الصباح' : 'المساء');
    }
    final next = _nextReminder;
    if (next == null) return 'التذكير الجاي: مفيش، المفاتيح مقفولة';
    return armedLine(next, now);
  }

  String _lastCheckLine() {
    final at = _lastWatchdogCheck;
    if (at == null) return 'آخر فحص: لسه ما حصلش';
    final now = DateTime.now();
    final sameDay = at.year == now.year && at.month == now.month && at.day == now.day;
    return sameDay
        ? 'آخر فحص: ${_clock(at)}'
        : 'آخر فحص: ${at.day}/${at.month} ${_clock(at)}';
  }

  Future<void> _updateSettings(AppSettings updated) async {
    setState(() => _settings = updated);
    await _storage.saveSettings(updated);
    widget.onSettingsChanged(updated);
    await _loadArmedNext();
    await _loadWatchdogCheck();
  }

  String _themeColorLabel(AppThemeColor color) {
    switch (color) {
      case AppThemeColor.green:
        return 'أخضر';
      case AppThemeColor.blue:
        return 'أزرق';
      case AppThemeColor.gold:
        return 'ذهبي';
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
        title: Text('ملاحظة', style: GoogleFonts.cairo()),
        content: SingleChildScrollView(
          child: SelectableText(
            message,
            style: GoogleFonts.cairo(fontSize: 13.5, height: 1.7),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('تمام', style: GoogleFonts.cairo()),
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

  Future<void> _pickSalawatTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: _settings.salawatReminderHour,
        minute: _settings.salawatReminderMinute,
      ),
    );
    if (picked == null) return;

    await _updateSettings(_settings.copyWith(
      salawatReminderHour: picked.hour,
      salawatReminderMinute: picked.minute,
    ));
    await _syncSalawat();
  }

  Future<void> _editSalawatTarget() async {
    final controller =
        TextEditingController(text: _settings.salawatTarget.toString());
    final value = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('عدد الصلاة على النبي', style: GoogleFonts.cairo()),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'العدد'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('إلغاء', style: GoogleFonts.cairo()),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
                ctx, int.tryParse(controller.text.trim()) ?? 0),
            child: Text('حفظ', style: GoogleFonts.cairo()),
          ),
        ],
      ),
    );
    if (value == null || value <= 0) return;
    await _updateSettings(_settings.copyWith(salawatTarget: value));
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
        _showSnackBar('الإشعارات مرفوضة من إعدادات الجهاز — فعّلها للتطبيق الأول');
        return false;
      case PermissionOutcome.error:
        _showSnackBar(
            'تعذر تهيئة الإشعارات: ${NotificationService.instance.lastError ?? 'خطأ غير معروف'}');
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
      _showSnackBar('بعتناه — لو مش ظاهر، افتح «حالة الإشعارات على الجهاز»');
    } else {
      _showSnackBar(
          'فشل الإشعار الفوري: ${NotificationService.instance.lastError ?? 'خطأ غير معروف'}');
    }
    if (mounted) {
      setState(() => _diagFuture = NotificationService.instance.diagnose());
    }
  }

  String _modeLabel(String mode) {
    switch (mode) {
      case 'alarmClock':
        return 'منبه النظام (alarmClock)';
      case 'exactAllowWhileIdle':
        return 'دقيق (exactAllowWhileIdle)';
      case 'inexactAllowWhileIdle':
        return 'غير دقيق (inexactAllowWhileIdle) — النظام مش هيضمن الوقت';
      case 'immediateFallback':
        return 'النظام رفض كل أنماط الجدولة، فبعتناه فورًا بدلها';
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
    _showSnackBar('المؤقت شغال، هستنى ٣٠ ثانية وأقولك النتيجة.');
    Timer(const Duration(seconds: 30), () async {
      final ok = await NotificationService.instance.showImmediateTest();
      if (!mounted) return;
      _showSnackBar(ok
          ? 'المؤقت اشتغل بعد ٣٠ ثانية وبعت الإشعار. لو ده وصل ومفيش تنبيه '
              'مجدول وصلك، المشكلة في تسليم الألارم من النظام مش في التطبيق.'
          : 'المؤقت اشتغل بس الإشعار فشل: '
              '${NotificationService.instance.lastError ?? 'سبب غير معروف'}');
    });
  }

  Future<void> _hardTest() async {
    await NotificationService.instance.requestPermission();
    final results = await NotificationService.instance.runHardFallbackTest();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('نتيجة الاختبار القوي', style: GoogleFonts.cairo()),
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
                'لو كل السطور «اتبعت» ومفيش حاجة ظهرت، يبقى النظام نفسه واقف '
                'الإشعارات للتطبيق — افتح «إعدادات إشعارات أذكاري» من تحت واسمح بها.',
                style: GoogleFonts.cairo(fontSize: 11.5, height: 1.6),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('تمام', style: GoogleFonts.cairo()),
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
      _showSnackBar('مقدرناش نفتح إعدادات الإشعارات، افتحها من إعدادات النظام');
    }
  }

  Future<void> _recreateChannel() async {
    await NotificationService.instance.recreateChannel();
    _showSnackBar('اتعملت قناة جديدة — جرّب «إشعار فوري»');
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
            ? 'اتظبط التنبيه، بس من غير ما نعرف النمط'
            : 'اتظبط بنمط: ${_modeLabel(mode)} — المفروض يوصلك خلال ١٠ ثواني',
        if (noReminder)
          'التنبيه التجريبي شغال، بس مفيش تذكير يومي متسجل — شغّل مفتاح '
              'الصباح أو المساء.',
      ].join('\n\n'));
      if (mounted) {
        setState(() => _diagFuture = NotificationService.instance.diagnose());
      }
      return;
    }
    final immediate = await NotificationService.instance.showImmediateTest();
    if (immediate) {
      _showSnackBar('المسار المجدول فشل، بس بعتنا إشعار فوري بدله');
    } else {
      _showSnackBar(
          'تعذر جدولة التنبيه: ${NotificationService.instance.lastError ?? 'خطأ غير معروف'}');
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
          text: 'نسخة احتياطية من تطبيق أذكاري',
        ),
      );
    } catch (_) {
      _showSnackBar('تعذر إنشاء النسخة الاحتياطية');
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
      _showSnackBar('تعذر قراءة الملف');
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
            ? 'تم استبدال البيانات بـ ${importResult.sectionsAdded} قسم'
            : 'تمت إضافة ${importResult.sectionsAdded} قسم و'
                '${importResult.azkarAdded} ذكر جديد',
      );
    } on BackupFormatException catch (e) {
      _showSnackBar(e.message);
    } catch (_) {
      _showSnackBar('تعذر استيراد النسخة الاحتياطية');
    } finally {
      if (mounted) setState(() => _isBackupBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('الإعدادات'),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          32 + MediaQuery.of(context).viewPadding.bottom,
        ),
        children: [
          _BannerRow(
            title: 'مركز التنبيهات',
            icon: Icons.notifications_active_rounded,
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (_) => const PrayerSettingsScreen(),
              ),
            ),
          ),
          const SizedBox(height: 10),
          // The three rows he pointed at, right under the notification banner.
          _ShortcutRow(
            title: 'اختيار صوت الأذان',
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (_) => const AdhanSoundScreen(),
              ),
            ),
          ),
          _ShortcutRow(
            title: 'ضبط صوت الأذان',
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (_) => const AdhanSoundScreen(section: AdhanSection.volume),
              ),
            ),
          ),
          _ShortcutRow(
            title: 'ضبط شاشة الأذان',
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (_) => const AdhanSoundScreen(section: AdhanSection.screen),
              ),
            ),
          ),
          _ShortcutRow(
            title: 'ضبط مواقيت الإقامة',
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (_) => const PrayerSettingsScreen(),
              ),
            ),
          ),
          _ShortcutRow(
            title: 'ضبط مواقيت اقتراب الصلاة',
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(builder: (_) => const ApproachScreen()),
            ),
          ),
          const SizedBox(height: 18),
          _SectionHeader(title: 'المظهر'),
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
                        'حجم الخط',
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
                        'سُمك الخط',
                        style: GoogleFonts.cairo(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SegmentedButton<FontWeight>(
                    segments: const [
                      ButtonSegment(
                        value: FontWeight.w300,
                        label: Text('خفيف'),
                      ),
                      ButtonSegment(
                        value: FontWeight.w400,
                        label: Text('عادي'),
                      ),
                      ButtonSegment(
                        value: FontWeight.w600,
                        label: Text('متوسط'),
                      ),
                      ButtonSegment(
                        value: FontWeight.w700,
                        label: Text('عريض'),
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
                        'لون التطبيق',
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
                        'محاذاة النص',
                        style: GoogleFonts.cairo(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SegmentedButton<TextAlign>(
                    segments: const [
                      ButtonSegment(
                        value: TextAlign.right,
                        icon: Icon(Icons.format_align_right),
                        label: Text('يمين'),
                      ),
                      ButtonSegment(
                        value: TextAlign.center,
                        icon: Icon(Icons.format_align_center),
                        label: Text('وسط'),
                      ),
                      ButtonSegment(
                        value: TextAlign.left,
                        icon: Icon(Icons.format_align_left),
                        label: Text('يسار'),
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
              title: Text('الوضع الداكن', style: GoogleFonts.cairo()),
              subtitle: Text(
                'تبديل بين الوضع الفاتح والداكن',
                style: GoogleFonts.cairo(fontSize: 12),
              ),
              value: _settings.isDark,
              onChanged: (value) =>
                  _updateSettings(_settings.copyWith(isDark: value)),
            ),
          ),
          const SizedBox(height: 24),
          _SectionHeader(title: 'الأذكار'),
          Card(
            child: SwitchListTile(
              secondary:
                  Icon(Icons.visibility_off, color: theme.colorScheme.primary),
              title: Text('إخفاء الأذكار المكتملة', style: GoogleFonts.cairo()),
              subtitle: Text(
                'إخفاء الذكر تلقائياً عند وصول العداد إلى صفر',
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
              title: Text('مواقيت الصلاة والتاريخ', style: GoogleFonts.cairo()),
              subtitle: Text(
                'المواقيت والعد التنازلي والتحكم اليدوي',
                style: GoogleFonts.cairo(fontSize: 12),
              ),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (ctx) => PrayerDashboardScreen(
                    continueLabel: 'رجوع',
                    onContinue: () => Navigator.pop(ctx),
                  ),
                ),
              ),
            ),
          ),
          _SectionHeader(title: 'العدادات والاهتزاز'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: Icon(Icons.event_repeat_rounded,
                      color: theme.colorScheme.primary),
                  title: Text('تصفير العدادات كل يوم', style: GoogleFonts.cairo()),
                  subtitle: Text(
                    'ترجع كل عدادات الأذكار لأولها مع بداية كل يوم جديد',
                    style: GoogleFonts.cairo(fontSize: 12),
                  ),
                  value: _settings.dailyResetEnabled,
                  onChanged: (value) => _updateSettings(
                    _settings.copyWith(dailyResetEnabled: value),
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
                          Text('اهتزاز الضغطة', style: GoogleFonts.cairo()),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SegmentedButton<int>(
                        segments: const [
                          ButtonSegment(value: 0, label: Text('إيقاف')),
                          ButtonSegment(value: 1, label: Text('خفيف')),
                          ButtonSegment(value: 2, label: Text('متوسط')),
                          ButtonSegment(value: 3, label: Text('قوي')),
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
          _SectionHeader(title: 'التذكيرات'),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary:
                      Icon(Icons.wb_sunny_outlined, color: theme.colorScheme.primary),
                  title: Text('تذكير أذكار الصباح', style: GoogleFonts.cairo()),
                  subtitle: Text(
                    _settings.morningReminderEnabled
                        ? 'يومياً الساعة ${_clock(DateTime(2000, 1, 1, _settings.morningReminderHour, _settings.morningReminderMinute))}'
                        : 'غير مفعّل',
                    style: GoogleFonts.cairo(fontSize: 12),
                  ),
                  value: _settings.morningReminderEnabled,
                  onChanged: _toggleMorningReminder,
                ),
                if (_settings.morningReminderEnabled)
                  SwitchListTile(
                    contentPadding: const EdgeInsets.only(right: 16, left: 16),
                    secondary: const SizedBox(width: 24),
                    title: Text('صوت التنبيه',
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
                    title: Text('وقت التذكير', style: GoogleFonts.cairo(fontSize: 13)),
                    trailing: TextButton(
                      onPressed: _pickMorningTime,
                      child: Text(_formatTime(_settings.morningReminderTime)),
                    ),
                  ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: Icon(Icons.nights_stay_outlined,
                      color: theme.colorScheme.primary),
                  title: Text('تذكير أذكار المساء', style: GoogleFonts.cairo()),
                  subtitle: Text(
                    _settings.eveningReminderEnabled
                        ? 'يومياً الساعة ${_clock(DateTime(2000, 1, 1, _settings.eveningReminderHour, _settings.eveningReminderMinute))}'
                        : 'غير مفعّل',
                    style: GoogleFonts.cairo(fontSize: 12),
                  ),
                  value: _settings.eveningReminderEnabled,
                  onChanged: _toggleEveningReminder,
                ),
                if (_settings.eveningReminderEnabled)
                  SwitchListTile(
                    contentPadding: const EdgeInsets.only(right: 16, left: 16),
                    secondary: const SizedBox(width: 24),
                    title: Text('صوت التنبيه',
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
                    title: Text('وقت التذكير', style: GoogleFonts.cairo(fontSize: 13)),
                    trailing: TextButton(
                      onPressed: _pickEveningTime,
                      child: Text(_formatTime(_settings.eveningReminderTime)),
                    ),
                  ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: Icon(Icons.favorite_rounded,
                      color: theme.colorScheme.primary),
                  title: Text('تذكير الصلاة على النبي',
                      style: GoogleFonts.cairo()),
                  subtitle: Text(
                    _settings.salawatReminderEnabled
                        ? 'كل ${_settings.salawatIntervalMinutes} دقيقة · '
                            '${_settings.salawatRepeat} مرات · '
                            '${_settings.salawatTarget} مرة في كل تنبيه'
                        : 'غير مفعّل',
                    style: GoogleFonts.cairo(fontSize: 12),
                  ),
                  value: _settings.salawatReminderEnabled,
                  onChanged: _toggleSalawatReminder,
                ),
                if (_settings.salawatReminderEnabled)
                  SwitchListTile(
                    contentPadding: const EdgeInsets.only(right: 16, left: 16),
                    secondary: const SizedBox(width: 24),
                    title: Text('صوت التنبيه',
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
                        Text('كل قد إيه؟',
                            style: GoogleFonts.cairo(fontSize: 13)),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final minutes in [15, 30, 60, 120])
                              ChoiceChip(
                                label: Text(
                                  minutes < 60
                                      ? '$minutes دقيقة'
                                      : '${minutes ~/ 60} ساعة',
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
                              child: Text('عدد التكرارات',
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
                  ListTile(
                    contentPadding:
                        const EdgeInsets.only(right: 16, left: 16, bottom: 4),
                    leading: const SizedBox(width: 24),
                    title: Text('وقت أول تنبيه',
                        style: GoogleFonts.cairo(fontSize: 13)),
                    trailing: TextButton(
                      onPressed: _pickSalawatTime,
                      child: Text(_formatTime(TimeOfDay(
                          hour: _settings.salawatReminderHour,
                          minute: _settings.salawatReminderMinute))),
                    ),
                  ),
                  ListTile(
                    contentPadding:
                        const EdgeInsets.only(right: 16, left: 16, bottom: 4),
                    leading: const SizedBox(width: 24),
                    title: Text('العدد في التنبيه',
                        style: GoogleFonts.cairo(fontSize: 13)),
                    trailing: TextButton(
                      onPressed: _editSalawatTarget,
                      child: Text('${_settings.salawatTarget} مرة'),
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
                            label: Text('اسمح بالتشغيل بدون قيود',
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
                  title: Text('إشعار بعد ١٠ ثواني',
                      style: GoogleFonts.cairo()),
                  subtitle: Text(
                    'بيختبر مسار التنبيه المجدول (الألارم)',
                    style: GoogleFonts.cairo(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: _testNotification,
                ),
                const Divider(height: 1),
                ExpansionTile(
                  leading: Icon(Icons.help_outline_rounded,
                      color: theme.colorScheme.primary),
                  title: Text('المشكلة مستمرة؟',
                      style: GoogleFonts.cairo()),
                  subtitle: Text(
                    'الفحوصات التفصيلية وإعدادات النظام',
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
                  title: Text('إشعار فوري', style: GoogleFonts.cairo()),
                  subtitle: Text(
                    'بيختبر إذن الإشعارات والقناة على طول',
                    style: GoogleFonts.cairo(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: _testImmediate,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.timer_rounded,
                      color: theme.colorScheme.primary),
                  title: Text('اختبار المؤقت الداخلي (٣٠ ثانية)',
                      style: GoogleFonts.cairo()),
                  subtitle: Text(
                    'مؤقت جوه التطبيق من غير أي ألارم — بيقولك هل إرسال الإشعار نفسه شغال',
                    style: GoogleFonts.cairo(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: _timerTest,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.bolt_rounded,
                      color: theme.colorScheme.primary),
                  title: Text('اختبار قوي (قنوات جديدة)',
                      style: GoogleFonts.cairo()),
                  subtitle: Text(
                    'بيبعت على قناتين جديدتين لحظيًا + القناة الأساسية، ويقولك كل واحدة اتبعتت ولا لأ',
                    style: GoogleFonts.cairo(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: _hardTest,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.notifications_active_rounded,
                      color: theme.colorScheme.primary),
                  title: Text('إعدادات إشعارات أذكاري',
                      style: GoogleFonts.cairo()),
                  subtitle: Text(
                    'تفتح شاشة إشعارات التطبيق في النظام مباشرة',
                    style: GoogleFonts.cairo(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_left),
                  onTap: _openNotificationSettings,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.cleaning_services_rounded,
                      color: theme.colorScheme.primary),
                  title: Text('إعادة إنشاء قناة الإشعارات',
                      style: GoogleFonts.cairo()),
                  subtitle: Text(
                    'لو القناة متقفلة من النظام، بنعمل واحدة جديدة بنفس الاسم',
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
                        String yn(bool v) => v ? 'نعم' : 'لا';
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 8, bottom: 4),
                              child: Text('حالة الإشعارات على الجهاز',
                                  style: GoogleFonts.cairo(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700)),
                            ),
                            _diagRow('تهيئة الإشعارات', yn(d.initialized)),
                            _diagRow('إذن الإشعارات (POST_NOTIFICATIONS)',
                                yn(d.notificationsEnabled)),
                            _diagRow(
                                'النظام بيقول الإشعارات مفتوحة',
                                d.osEnabled == null
                                    ? 'غير معروف'
                                    : (d.osEnabled! ? 'نعم' : 'لا')),
                            _diagRow(
                                'مصدر التثبيت',
                                d.installer == null
                                    ? 'غير معروف'
                                    : (d.installer == 'com.android.vending'
                                        ? 'جوجل بلاي'
                                        : (d.installer == 'unknown'
                                            ? 'غير معروف (تثبيت يدوي)'
                                            : d.installer!))),
                            _diagRow('قناة الإشعارات موجودة',
                                yn(d.channelExists)),
                            _diagRow('القناة متقفلة',
                                d.channelBlocked ? 'نعم' : 'لا'),
                            _diagRow('أهمية القناة',
                                d.channelImportance ?? 'غير معروفة'),
                            _diagRow('التنبيهات الدقيقة مسموحة',
                                yn(d.exactAllowed)),
                            _diagRow('نمط آخر تنبيه مجدول',
                                d.lastScheduleMode == null
                                    ? 'لسه ما اتجدولش'
                                    : _modeLabel(d.lastScheduleMode!)),
                            _diagRow('أيقونة احتياطية',
                                d.usingFallbackIcon ? 'نعم' : 'لا'),
                            _diagRow(
                                'مستثنى من توفير البطارية',
                                d.batteryExempt == null
                                    ? 'غير معروف'
                                    : (d.batteryExempt! ? 'نعم' : 'لا')),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: _openExactAlarmSettings,
                                icon: const Icon(Icons.alarm_rounded,
                                    size: 18),
                                label: Text('اسمح بالمنبهات والتذكيرات',
                                    style: GoogleFonts.cairo(fontSize: 12.5)),
                              ),
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton.icon(
                                onPressed: _openNotificationSettings,
                                icon: const Icon(Icons.notifications_rounded,
                                    size: 18),
                                label: Text('افتح إعدادات إشعارات أذكاري',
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
                                label: Text('اسمح بالتشغيل بدون قيود',
                                    style: GoogleFonts.cairo(fontSize: 12.5)),
                              ),
                            ),
                            if (d.lastError != null)
                              _diagRow('آخر خطأ', d.lastError!),
                            const SizedBox(height: 8),
                            Text(
                              'على أوبو (ColorOS) لازم كمان:\n'
                              '١) الإعدادات ← التطبيقات ← أذكاري ← الإشعارات (اسمح بها)\n'
                              '٢) الإعدادات ← التطبيقات ← أذكاري ← المنبهات والتذكيرات (اسمح) — من غيرها النظام بيأجل التنبيه\n'
                              '٣) الإعدادات ← التطبيقات ← أذكاري ← التشغيل التلقائي (اسمح)\n'
                              '٤) الإعدادات ← البطارية ← أذكاري ← السماح بالنشاط في الخلفية بدون قيود',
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
            title: 'المزيد',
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
          _SectionHeader(title: 'النسخ الاحتياطي والاستعادة'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.upload_rounded,
                      color: theme.colorScheme.primary),
                  title: Text('تصدير نسخة احتياطية', style: GoogleFonts.cairo()),
                  subtitle: Text(
                    'حفظ جميع الأقسام والأذكار والإعدادات في ملف JSON',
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
                  title: Text('استيراد نسخة احتياطية', style: GoogleFonts.cairo()),
                  subtitle: Text(
                    'استعادة البيانات من ملف نسخة احتياطية (دمج أو استبدال)',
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
                      'يتم حفظ جميع الإعدادات تلقائياً على جهازك.',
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
              title: Text('عن التطبيق وسياسة الخصوصية',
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
              title: Text('قيّم التطبيق', style: GoogleFonts.cairo()),
              subtitle: Text(
                'لو عجبك التطبيق، قيّمه على جوجل بلاي',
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
      color: const Color(0xFF1B5E20),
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

/// A plain row with a chevron, grouped above the banner.
class _ShortcutRow extends StatelessWidget {
  final String title;
  final VoidCallback onTap;

  const _ShortcutRow({required this.title, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      title: Text(title, style: GoogleFonts.cairo(fontSize: 14.5)),
      trailing: const Icon(Icons.chevron_left_rounded),
      onTap: onTap,
    );
  }
}
