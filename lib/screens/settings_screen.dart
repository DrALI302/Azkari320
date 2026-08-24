import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/app_settings.dart';
import '../services/storage_service.dart';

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

  @override
  void initState() {
    super.initState();
    _settings = widget.settings;
  }

  Future<void> _updateSettings(AppSettings updated) async {
    setState(() => _settings = updated);
    await _storage.saveSettings(updated);
    widget.onSettingsChanged(updated);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('الإعدادات'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: [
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
                    style: GoogleFonts.amiri(fontSize: _settings.fontSize),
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
