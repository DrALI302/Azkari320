import 'dart:io';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:file_selector/file_selector.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path_provider/path_provider.dart';

import '../services/notification_service.dart';
import '../services/prayer_service.dart';
import '../l10n/app_strings.dart';

/// Full manual control over the prayer screen: city/coordinates, calculation
/// method, Hijri date adjustment, and per-prayer manual times.
class PrayerSettingsScreen extends StatefulWidget {
  const PrayerSettingsScreen({super.key});

  @override
  State<PrayerSettingsScreen> createState() => _PrayerSettingsScreenState();
}

class _PrayerSettingsScreenState extends State<PrayerSettingsScreen> {
  final _service = PrayerService.instance;
  PrayerSettings? _s;
  final _latCtrl = TextEditingController();
  final _lngCtrl = TextEditingController();

  @override
  bool? _fullScreenAllowed;
  List<String> _personalAdhanKeys = const [];

  void initState() {
    super.initState();
    _load();
    _loadFullScreenState();
    _loadPersonalAdhan();
  }

  /// The four recordings he supplied, in the order he named them, labelled with
  /// the reciter's name. Only the ones compiled into this build are offered, so
  /// a label can never point at a file that is not there.
  static Map<String, String> get _reciters => {
    'islam': L.pick('إسلام صبحي', "Islam Sobhi"),
    'qatami': L.pick('ناصر القطامي', "Nasser Al-Qatami"),
    'jazi': L.pick('محمد جازي', "Mohamed Jazi"),
    'omar': L.pick('عمر هشام', "Omar Hisham"),
  };

  Future<void> _loadPersonalAdhan() async {
    final keys = await NotificationService.instance.personalAdhanKeys();
    if (!mounted) return;
    setState(() => _personalAdhanKeys = keys);
  }

  List<DropdownMenuItem<String>> _soundItems(PrayerSettings s, PrayerKey key) {
    return [
      DropdownMenuItem(value: 'cc0', child: Text(L.pick('أذان (تسجيل ١)', "Adhan (recording 1)"))),
      DropdownMenuItem(value: 'ccsa', child: Text(L.pick('أذان (تسجيل ٢)', "Adhan (recording 2)"))),
      for (final k in _personalAdhanKeys)
        if (_reciters.containsKey(k))
          DropdownMenuItem(value: k, child: Text(L.pick('أذان — ${_reciters[k]}', "Adhan — ${_reciters[k]}"))),
      DropdownMenuItem(value: 'default', child: Text(L.pick('نغمة النظام', "System ringtone"))),
      DropdownMenuItem(value: 'silent', child: Text(L.pick('صامت', "Silent"))),
      if (s.customFileFor(key) != null)
        DropdownMenuItem(value: 'custom', child: Text(L.pick('من موبايلك', "From your phone"))),
    ];
  }

  /// A saved choice that is no longer in the list (a recording dropped from a
  /// build, a file he deleted) must not blow up the dropdown; it falls back to
  /// the bundled clip, which is what the player falls back to as well.
  String _soundValueFor(PrayerSettings s, PrayerKey key) {
    final saved = s.soundFor(key);
    final allowed = _soundItems(s, key).map((e) => e.value).toSet();
    return allowed.contains(saved) ? saved : 'cc0';
  }

  Future<void> _loadFullScreenState() async {
    final ok = await NotificationService.instance.canUseFullScreenIntent();
    if (!mounted) return;
    setState(() => _fullScreenAllowed = ok);
  }

  @override
  void dispose() {
    _latCtrl.dispose();
    _lngCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final s = await _service.load();
    if (!mounted) return;
    setState(() {
      _s = s;
      _latCtrl.text = s.latitude.toString();
      _lngCtrl.text = s.longitude.toString();
    });
  }

  Future<void> _update(PrayerSettings s) async {
    setState(() => _s = s);
    await _service.save(s);
    // Keep the armed alarms in step with the switches.
    await NotificationService.instance.syncAdhan(s);
    await NotificationService.instance.syncApproach(s);
  }

  /// Copies a recording the user picked into the app's own storage, so the
  /// adhan still plays after the picker's temporary permission is gone.
  Future<void> _pickAdhanFile(PrayerKey key) async {
    try {
      const audio = XTypeGroup(label: 'audio', extensions: ['mp3', 'm4a', 'ogg', 'wav', 'aac', 'opus']);
      final picked = await openFile(acceptedTypeGroups: const [audio]);
      if (picked == null) return;

      final dir = await getApplicationDocumentsDirectory();
      final ext = picked.name.contains('.')
          ? picked.name.substring(picked.name.lastIndexOf('.'))
          : '.mp3';
      final target = File('${dir.path}/adhan_${key.name}$ext');
      await File(picked.path).copy(target.path);

      final map = Map<String, String>.from(_s!.adhanCustomFile);
      map[key.name] = target.path;
      final sounds = Map<String, String>.from(_s!.adhanSound);
      sounds[key.name] = 'custom';
      await _update(_s!.copyWith(adhanSound: sounds, adhanCustomFile: map));
    } catch (e) {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(L.pick('تعذر فتح الملف', "Could not open the file"), style: GoogleFonts.cairo()),
          content: SelectableText(
            L.pick('مقدرناش نقرا الملف ده ($e). جرّب ملف تاني من مدير الملفات، ', "Could not read this file ($e). Try another file from the file manager, ") +
            L.pick('أو انسخه الأول لمجلد التنزيلات.', "or copy it to the Downloads folder first."),
            style: GoogleFonts.cairo(fontSize: 13, height: 1.7),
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
  }

  void _applyPreset(CityPreset c) {
    _latCtrl.text = c.lat.toString();
    _lngCtrl.text = c.lng.toString();
    _update(_s!.copyWith(
        cityName: c.name,
        cityGovernorate: c.gov,
        latitude: c.lat,
        longitude: c.lng));
  }

  void _applyCustomCoords() {
    final lat = double.tryParse(_latCtrl.text.trim());
    final lng = double.tryParse(_lngCtrl.text.trim());
    if (lat == null || lng == null || lat.abs() > 90 || lng.abs() > 180) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(L.pick('إحداثيات غير صحيحة', "Those coordinates are not valid"))),
      );
      return;
    }
    _update(_s!.copyWith(
        cityName: L.pick('موقع مخصص', "Custom location"),
        cityGovernorate: '',
        latitude: lat,
        longitude: lng));
    FocusScope.of(context).unfocus();
  }

  bool _locating = false;

  /// Uses the device GPS for the prayer calculation. If the user refuses the
  /// permission or the fix fails, nothing changes and the manual city and
  /// coordinates stay in charge.
  Future<void> _useCurrentLocation() async {
    setState(() => _locating = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _toast(L.pick('خدمة الموقع مقفولة من إعدادات الجهاز', "Location is switched off in the device settings"));
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _toast(L.pick('لم يتم السماح بالموقع، تقدر تختار المدينة أو تكتب الإحداثيات يدوياً', "Location was not allowed; you can pick the city or type the coordinates yourself"));
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: AndroidSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: const Duration(seconds: 25),
          // The platform location manager, not the Google Play services one:
          // Huawei phones have no Play services and would otherwise never get
          // a fix.
          forceLocationManager: true,
        ),
      );
      _latCtrl.text = pos.latitude.toStringAsFixed(4);
      _lngCtrl.text = pos.longitude.toStringAsFixed(4);
      await _update(_s!.copyWith(
        cityName: L.pick('موقعي الحالي', "My current location"),
        cityGovernorate: '',
        latitude: pos.latitude,
        longitude: pos.longitude,
      ));
      _toast(L.pick('تم ضبط المواقيت على موقعك الحالي', "The times are set to your current location"));
    } catch (e) {
      _toast(L.pick('تعذر تحديد الموقع، اختار المدينة أو اكتب الإحداثيات يدوياً', "Could not get the location; pick the city or type the coordinates yourself"));
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pickIqama(PrayerSettings s, PrayerKey key) async {
    const choices = [0, 5, 10, 15, 20, 25, 30, 35, 40, 45];
    final picked = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Text(L.pick('الإقامة بعد أذان ${kPrayerNames[key]}', "Iqama after the ${kPrayerNames[key]} adhan"),
                  style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
            ),
            for (final m in choices)
              ListTile(
                title: Text(m == 0 ? L.pick('بنفس وقت الأذان', "At the adhan itself") : L.pick('+$m دقيقة', "+$m minutes"),
                    style: GoogleFonts.cairo()),
                trailing: s.iqamaMinutesFor(key) == m
                    ? const Icon(Icons.check, size: 20)
                    : null,
                onTap: () => Navigator.pop(ctx, m),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    await _update(s.copyWith(
      iqamaMinutes: {...s.iqamaMinutes, key.name: picked},
    ));
  }

  Future<void> _pickManual(PrayerKey key, PrayerEntry current) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current.time),
    );
    if (picked == null || !mounted) return;
    final hh = picked.hour.toString().padLeft(2, '0');
    final mm = picked.minute.toString().padLeft(2, '0');
    _update(_s!.copyWith(
      manualTimes: {..._s!.manualTimes, key.name: '$hh:$mm'},
    ));
  }

  void _clearManual(PrayerKey key) {
    final m = Map<String, String>.from(_s!.manualTimes)..remove(key.name);
    _update(_s!.copyWith(manualTimes: m));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = _s;
    if (s == null) {
      return Scaffold(
        appBar: AppBar(title: Text(L.pick('إعدادات المواقيت', "Prayer time settings"))),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final entries = _service.timesFor(DateTime.now(), s);
    final hijri =
        HijriDate.fromGregorian(DateTime.now(), offset: s.hijriOffset);
    final presetNames = kCityPresets.map((c) => c.name).toSet();

    return Scaffold(
      appBar: AppBar(title: Text(L.pick('إعدادات المواقيت', "Prayer time settings"))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: SwitchListTile(
              secondary:
                  Icon(Icons.home_outlined, color: theme.colorScheme.primary),
              title: Text(L.pick('إظهار شاشة المواقيت بعد الافتتاحية', "Show the prayer screen after the splash"),
                  style: GoogleFonts.cairo()),
              value: s.showAfterSplash,
              onChanged: (v) => _update(s.copyWith(showAfterSplash: v)),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(L.pick('المدينة', "City"), style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: presetNames.contains(s.cityName) ? s.cityName : null,
                    hint: Text(s.cityName),
                    items: [
                      for (final c in kCityPresets)
                        DropdownMenuItem(
                          value: c.name,
                          child: Text(
                            c.label,
                            style: GoogleFonts.cairo(fontSize: 13.5),
                          ),
                        ),
                    ],
                    onChanged: (name) {
                      if (name == null) return;
                      _applyPreset(kCityPresets.firstWhere((c) => c.name == name));
                    },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _latCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true, signed: true),
                          textDirection: TextDirection.ltr,
                          decoration: InputDecoration(
                              labelText: L.pick('خط العرض', "Latitude"),
                              border: const OutlineInputBorder()),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _lngCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true, signed: true),
                          textDirection: TextDirection.ltr,
                          decoration: InputDecoration(
                              labelText: L.pick('خط الطول', "Longitude"),
                              border: const OutlineInputBorder()),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _applyCustomCoords,
                      icon: const Icon(Icons.check),
                      label: Text(L.pick('تطبيق الإحداثيات', "Apply the coordinates")),
                    ),
                  ),
                  const Divider(height: 20),
                  OutlinedButton.icon(
                    onPressed: _locating ? null : _useCurrentLocation,
                    icon: _locating
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.my_location),
                    label: Text(_locating
                        ? L.pick('جاري تحديد موقعك...', "Getting your location...")
                        : L.pick('استخدم موقعي الحالي (GPS)', "Use my current location (GPS)")),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(L.pick('طريقة الحساب', "Calculation method"),
                      style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: kCalcMethods.containsKey(s.method) ? s.method : 'egyptian',
                    items: [
                      for (final e in kCalcMethods.entries)
                        DropdownMenuItem(value: e.key, child: Text(e.value)),
                    ],
                    onChanged: (v) {
                      if (v != null) _update(s.copyWith(method: v));
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(L.pick('المذهب الحنفي في العصر', "Hanafi school for Asr"), style: GoogleFonts.cairo()),
                    value: s.hanafi,
                    onChanged: (v) => _update(s.copyWith(hanafi: v)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(L.pick('تنبيه الأذان', "Adhan alert"),
                      style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(
                    L.pick('إشعار عند دخول وقت كل صلاة، بنفس مسار التنبيهات. ', "A notification when each prayer comes in, on the same alert route. ") +
                    L.pick('الشروق مش أذان.', "Sunrise is not an adhan."),
                    style: GoogleFonts.cairo(
                        fontSize: 12, height: 1.6),
                  ),
                  for (final key in PrayerKey.values)
                    if (key != PrayerKey.sunrise) ...[
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(kPrayerNames[key]!,
                            style: GoogleFonts.cairo()),
                        value: s.adhanFor(key),
                        onChanged: (v) {
                          final map = Map<String, bool>.from(s.adhanEnabled);
                          map[key.name] = v;
                          _update(s.copyWith(adhanEnabled: map));
                        },
                      ),
                      if (s.adhanFor(key))
                        Padding(
                          padding: const EdgeInsets.only(right: 16, bottom: 6),
                          child: Row(
                            children: [
                              Text(L.pick('الصوت', "Sound"),
                                  style: GoogleFonts.cairo(fontSize: 12.5)),
                              const SizedBox(width: 12),
                              Expanded(
                                child: DropdownButton<String>(
                                  isExpanded: true,
                                  value: _soundValueFor(s, key),
                                  items: _soundItems(s, key),
                                  onChanged: (v) {
                                    if (v == null) return;
                                    final map =
                                        Map<String, String>.from(s.adhanSound);
                                    map[key.name] = v;
                                    _update(s.copyWith(adhanSound: map));
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.only(right: 16, bottom: 8),
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: () => _pickAdhanFile(key),
                            icon: const Icon(Icons.folder_open_rounded, size: 18),
                            label: Text(L.pick('اختار أذان من موبايلك', "Pick an adhan from your phone"),
                                style: GoogleFonts.cairo(fontSize: 12.5)),
                          ),
                        ),
                      ),
                    ],
                  const Divider(height: 24),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(L.pick('شاشة الأذان بملء الشاشة', "Full-screen adhan"),
                        style: GoogleFonts.cairo()),
                    subtitle: Text(
                      L.pick('بتفتح شاشة الأذان وتشتغل حتى لو التطبيق مقفول. لو النظام ', "Opens the adhan screen and runs even when the app is closed. If the system ") +
                      L.pick('منعها، الإشعار بصوته بيوصل برضه.', "blocks it, the notification still arrives with its sound."),
                      style: GoogleFonts.cairo(fontSize: 11.5, height: 1.5),
                    ),
                    value: s.adhanFullScreen,
                    onChanged: (v) => _update(s.copyWith(adhanFullScreen: v)),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(L.pick('فتح شاشة الأذان مسموح من النظام', "The system allows the adhan screen"),
                        style: GoogleFonts.cairo(fontSize: 13)),
                    subtitle: Text(
                      _fullScreenAllowed == null
                          ? L.pick('بنقرأ الحالة…', "Reading the state…")
                          : (_fullScreenAllowed!
                              ? L.pick('نعم — الشاشة هتفتح مع الأذان', "Yes — the screen will open with the adhan")
                              : L.pick('لا — النظام مانع فتح الشاشة. الإشعار بصوته ', "No — the system blocks it. The notification arrives with its sound ") +
                                  L.pick('هيوصل، بس الشاشة مش هتفتح لحد ما تسمح بها.', "but the screen will not open until you allow it.")),
                      style: GoogleFonts.cairo(fontSize: 11.5, height: 1.5),
                    ),
                    trailing: _fullScreenAllowed == false
                        ? TextButton(
                            onPressed: () async {
                              await NotificationService.instance
                                  .openFullScreenIntentSettings();
                              await _loadFullScreenState();
                            },
                            child: Text(L.pick('اسمح', "Allow"), style: GoogleFonts.cairo()),
                          )
                        : null,
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(L.pick('مستوى صوت الأذان', "Adhan volume"),
                        style: GoogleFonts.cairo(fontSize: 13)),
                    subtitle: Slider(
                      value: s.adhanVolume,
                      min: 0.1,
                      max: 1.0,
                      divisions: 9,
                      label: '${(s.adhanVolume * 100).round()}%',
                      onChanged: (v) => _update(s.copyWith(adhanVolume: v)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text(L.pick('تعديل التاريخ الهجري', "Adjust the hijri date"),
                      style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(hijri.format(),
                      style: GoogleFonts.amiri(fontSize: 22)),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton.filledTonal(
                        onPressed: s.hijriOffset > -3
                            ? () => _update(s.copyWith(hijriOffset: s.hijriOffset - 1))
                            : null,
                        icon: const Icon(Icons.remove),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Text(
                          s.hijriOffset == 0
                              ? L.pick('بدون تعديل', "No adjustment")
                              : (s.hijriOffset > 0
                                  ? L.pick('+${s.hijriOffset} يوم', "+${s.hijriOffset} days")
                                  : L.pick('${s.hijriOffset} يوم', "${s.hijriOffset} days")),
                          style: GoogleFonts.cairo(),
                        ),
                      ),
                      IconButton.filledTonal(
                        onPressed: s.hijriOffset < 3
                            ? () => _update(s.copyWith(hijriOffset: s.hijriOffset + 1))
                            : null,
                        icon: const Icon(Icons.add),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text(L.pick('ضبط مواقيت الإقامة', "Set the iqama times"),
                        style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      L.pick('دقايق بعد الأذان — الافتراضي ${PrayerSettings.defaultIqamaMinutes} دقيقة', "Minutes after the adhan — the default is ${PrayerSettings.defaultIqamaMinutes}"),
                      style: GoogleFonts.cairo(
                          fontSize: 11,
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.6)),
                    ),
                  ),
                ),
                for (final key in PrayerKey.values)
                  if (key != PrayerKey.sunrise)
                    ListTile(
                      dense: true,
                      title: Text(kPrayerNames[key]!,
                          style: GoogleFonts.cairo()),
                      trailing: TextButton(
                        onPressed: () => _pickIqama(s, key),
                        child: Text(
                          L.pick('+${s.iqamaMinutesFor(key)} دقيقة', "+${s.iqamaMinutesFor(key)} minutes"),
                          style: GoogleFonts.cairo(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text(L.pick('ضبط الأوقات يدوياً', "Set the times by hand"),
                        style: GoogleFonts.cairo(fontWeight: FontWeight.bold)),
                  ),
                ),
                for (final e in entries)
                  ListTile(
                    title: Text(e.name, style: GoogleFonts.cairo()),
                    subtitle: Text(e.isManual ? L.pick('يدوي', "Manual") : L.pick('تلقائي', "Automatic"),
                        style: GoogleFonts.cairo(
                            fontSize: 11,
                            color: e.isManual ? theme.colorScheme.primary : null)),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (e.isManual)
                          IconButton(
                            tooltip: L.pick('رجوع للتلقائي', "Back to automatic"),
                            onPressed: () => _clearManual(e.key),
                            icon: const Icon(Icons.restart_alt),
                          ),
                        TextButton(
                          onPressed: () => _pickManual(e.key, e),
                          child: Text(formatClock(e.time)),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
