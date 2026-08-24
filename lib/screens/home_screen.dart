import 'package:flutter/material.dart';

import '../models/app_settings.dart';
import '../models/section.dart';
import '../services/storage_service.dart';
import '../widgets/add_section_sheet.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/empty_state.dart';
import '../widgets/section_card.dart';
import 'azkar_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  final AppSettings settings;
  final ValueChanged<AppSettings> onSettingsChanged;

  const HomeScreen({
    super.key,
    required this.settings,
    required this.onSettingsChanged,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _storage = StorageService.instance;
  List<Section> _sections = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadSections();
  }

  Future<void> _loadSections() async {
    final sections = await _storage.loadSections();
    if (!mounted) return;
    setState(() {
      _sections = sections;
      _isLoading = false;
    });
  }

  Future<void> _openSettings() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (context) => SettingsScreen(
          settings: widget.settings,
          onSettingsChanged: widget.onSettingsChanged,
        ),
      ),
    );
  }

  Future<void> _addSection() async {
    final name = await showSectionSheet(context: context);
    if (name == null || !mounted) return;

    if (_sections.any((s) => s.name == name)) {
      _showSnackBar('القسم موجود بالفعل');
      return;
    }

    final section = Section(
      id: StorageService.generateId(),
      name: name,
      azkar: [],
    );

    await _storage.addSection(section);
    await _loadSections();
  }

  Future<void> _editSection(Section section) async {
    final name = await showSectionSheet(
      context: context,
      title: 'تعديل القسم',
      initialName: section.name,
      confirmLabel: 'حفظ',
    );
    if (name == null || !mounted) return;

    if (_sections.any((s) => s.id != section.id && s.name == name)) {
      _showSnackBar('القسم موجود بالفعل');
      return;
    }

    section.name = name;
    await _storage.updateSection(section);
    await _loadSections();
  }

  Future<void> _deleteSection(Section section) async {
    final confirmed = await showConfirmDialog(
      context: context,
      title: 'حذف القسم',
      message: 'هل أنت متأكد من حذف "${section.name}" وجميع أذكاره؟',
    );

    if (confirmed != true || !mounted) return;

    await _storage.deleteSection(section.id);
    await _loadSections();
  }

  Future<void> _openSection(Section section) async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => AzkarScreen(
          sectionId: section.id,
          settings: widget.settings,
        ),
      ),
    );

    if (mounted) await _loadSections();
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('أذكاري'),
        actions: [
          IconButton(
            tooltip: 'الإعدادات',
            onPressed: _openSettings,
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addSection,
        icon: const Icon(Icons.add),
        label: const Text('قسم جديد'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _sections.isEmpty
              ? EmptyState(
                  icon: Icons.menu_book_outlined,
                  title: 'لا توجد أقسام',
                  subtitle: 'ابدأ بإضافة قسم جديد لتنظيم أذكارك',
                  actionLabel: 'إضافة قسم',
                  onAction: _addSection,
                )
              : RefreshIndicator(
                  onRefresh: _loadSections,
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
                    itemCount: _sections.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 14),
                    itemBuilder: (context, index) {
                      final section = _sections[index];
                      return SectionCard(
                        key: ValueKey(section.id),
                        section: section,
                        hideCompleted: widget.settings.hideCompleted,
                        onTap: () => _openSection(section),
                        onEdit: () => _editSection(section),
                        onDelete: () => _deleteSection(section),
                      );
                    },
                  ),
                ),
    );
  }
}
