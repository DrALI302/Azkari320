import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../data/default_data.dart';
import '../models/app_settings.dart';
import '../models/section.dart';
import '../models/zekr.dart';

class StorageService {
  StorageService._();
  static final StorageService instance = StorageService._();

  static const _sectionsKey = 'sections_v2';
  static const _settingsKey = 'app_settings_v1';
  static const _themeKey = 'isDark';
  static const _legacySectionsKey = 'sections';

  SharedPreferences? _prefs;

  Future<SharedPreferences> get prefs async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  Future<AppSettings> loadSettings() async {
    final p = await prefs;
    final data = p.getString(_settingsKey);

    if (data != null) {
      return AppSettings.fromJson(jsonDecode(data) as Map<String, dynamic>);
    }

    final legacyIsDark = p.getBool(_themeKey) ?? true;
    final settings = AppSettings(isDark: legacyIsDark);
    await saveSettings(settings);
    return settings;
  }

  Future<void> saveSettings(AppSettings settings) async {
    final p = await prefs;
    await p.setString(_settingsKey, jsonEncode(settings.toJson()));
    await p.setBool(_themeKey, settings.isDark);
  }

  Future<bool> loadThemeIsDark() async {
    final settings = await loadSettings();
    return settings.isDark;
  }

  Future<void> saveThemeIsDark(bool isDark) async {
    final settings = await loadSettings();
    await saveSettings(settings.copyWith(isDark: isDark));
  }

  Future<List<Section>> loadSections() async {
    final p = await prefs;
    final data = p.getString(_sectionsKey);

    if (data != null) {
      final list = jsonDecode(data) as List<dynamic>;
      return list
          .map((e) => Section.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    final migrated = await _migrateLegacySections(p);
    if (migrated != null) {
      await saveSections(migrated);
      return migrated;
    }

    final defaults = DefaultData.initialSections();
    await saveSections(defaults);
    return defaults;
  }

  Future<List<Section>?> _migrateLegacySections(
    SharedPreferences p,
  ) async {
    final legacy = p.getString(_legacySectionsKey);
    if (legacy == null) return null;

    final names = List<String>.from(jsonDecode(legacy) as List);
    final sections = <Section>[];

    for (var i = 0; i < names.length; i++) {
      final name = names[i];
      final defaultSection = DefaultData.findDefaultByName(name);

      if (defaultSection != null) {
        sections.add(defaultSection.copyWith());
      } else {
        sections.add(
          Section(
            id: 'custom_${DateTime.now().millisecondsSinceEpoch}_$i',
            name: name,
            azkar: [],
          ),
        );
      }
    }

    await p.remove(_legacySectionsKey);
    return sections;
  }

  Future<void> saveSections(List<Section> sections) async {
    final p = await prefs;
    final encoded = jsonEncode(sections.map((s) => s.toJson()).toList());
    await p.setString(_sectionsKey, encoded);
  }

  Future<Section?> getSectionById(String sectionId) async {
    final sections = await loadSections();
    for (final section in sections) {
      if (section.id == sectionId) return section;
    }
    return null;
  }

  Future<void> updateSection(Section updated) async {
    final sections = await loadSections();
    final index = sections.indexWhere((s) => s.id == updated.id);
    if (index == -1) return;
    sections[index] = updated;
    await saveSections(sections);
  }

  Future<void> addSection(Section section) async {
    final sections = await loadSections();
    sections.add(section);
    await saveSections(sections);
  }

  Future<void> deleteSection(String sectionId) async {
    final sections = await loadSections();
    sections.removeWhere((s) => s.id == sectionId);
    await saveSections(sections);
  }

  Future<void> reorderAzkar({
    required String sectionId,
    required int oldIndex,
    required int newIndex,
  }) async {
    final section = await getSectionById(sectionId);
    if (section == null) return;

    if (newIndex > oldIndex) newIndex--;
    final item = section.azkar.removeAt(oldIndex);
    section.azkar.insert(newIndex, item);
    await updateSection(section);
  }

  Future<bool> moveZekr({
    required String fromSectionId,
    required String toSectionId,
    required String zekrId,
  }) async {
    if (fromSectionId == toSectionId) return false;

    final sections = await loadSections();
    final fromIndex = sections.indexWhere((s) => s.id == fromSectionId);
    final toIndex = sections.indexWhere((s) => s.id == toSectionId);
    if (fromIndex == -1 || toIndex == -1) return false;

    final zekrIndex =
        sections[fromIndex].azkar.indexWhere((z) => z.id == zekrId);
    if (zekrIndex == -1) return false;

    final zekr = sections[fromIndex].azkar.removeAt(zekrIndex);
    sections[toIndex].azkar.add(zekr);
    await saveSections(sections);
    return true;
  }

  Future<void> updateZekr({
    required String sectionId,
    required Zekr zekr,
  }) async {
    final section = await getSectionById(sectionId);
    if (section == null) return;

    final index = section.azkar.indexWhere((z) => z.id == zekr.id);
    if (index == -1) return;

    section.azkar[index] = zekr;
    await updateSection(section);
  }

  Future<void> addZekr({
    required String sectionId,
    required Zekr zekr,
  }) async {
    final section = await getSectionById(sectionId);
    if (section == null) return;

    section.azkar.add(zekr);
    await updateSection(section);
  }

  Future<void> deleteZekr({
    required String sectionId,
    required String zekrId,
  }) async {
    final section = await getSectionById(sectionId);
    if (section == null) return;

    section.azkar.removeWhere((z) => z.id == zekrId);
    await updateSection(section);
  }

  Future<void> resetAllCounters(String sectionId) async {
    final section = await getSectionById(sectionId);
    if (section == null) return;

    for (final zekr in section.azkar) {
      zekr.resetCounter();
    }
    await updateSection(section);
  }

  static String generateId() =>
      DateTime.now().millisecondsSinceEpoch.toString();
}
