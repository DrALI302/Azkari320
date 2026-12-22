import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../data/prayer_azkar.dart';
import '../models/app_settings.dart';
import '../models/section.dart';
import '../models/zekr.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../widgets/azkar_notice.dart';
import 'azkar_screen.dart';
import '../l10n/app_strings.dart';

/// The colours the prayer-azkar section shares with the home grid.

/// أذكار الصلاة: the categories index, a full-width pill per category, then the
/// azkar of the chosen one with a counter and the source under each.
class PrayerAzkarScreen extends StatelessWidget {
  final AppSettings settings;

  const PrayerAzkarScreen({super.key, this.settings = const AppSettings()});

  /// أذكار بعد الصلاة is the one he asked to be editable, exactly like أذكار
  /// الصباح والمساء: the same sections, the same storage, so he can edit, add,
  /// delete and copy entries there. The first time it is opened the sourced
  /// entries are seeded into a real section; after that it is his to change.
  static const editableCategoryId = 'after_salam';
  static String get editableSectionName =>
      L.pick('أذكار بعد الصلاة', "After-prayer azkar");

  Future<void> _openEditable(BuildContext context) async {
    final storage = StorageService.instance;
    var sections = await storage.loadSections();
    var section =
        sections.where((s) => s.name == editableSectionName).firstOrNull;

    if (section == null) {
      final source = kPrayerZekrCategories
          .firstWhere((c) => c.id == editableCategoryId);
      section = Section(
        id: StorageService.generateId(),
        name: editableSectionName,
        azkar: [
          for (final e in source.entries)
            Zekr(
              id: StorageService.generateId(),
              title: L.pick('أذكار بعد الصلاة', "After-prayer azkar"),
              text: e.source.isEmpty ? e.text : '${e.text}\n\n${e.source}',
              repeat: e.repeat,
            ),
        ],
      );
      await storage.addSection(section);
      sections = await storage.loadSections();
      section = sections.firstWhere((s) => s.id == section!.id);
    }

    if (!context.mounted) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => AzkarScreen(
          sectionId: section!.id,
          settings: settings,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.appGround,
      appBar: AppBar(
        backgroundColor: context.appPrimary,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          L.pick('أذكار الصلاة', "Prayer azkar"),
          style: GoogleFonts.cairo(fontWeight: FontWeight.w600),
        ),
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [context.appSoft, context.appGround],
          ),
        ),
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
          itemCount: kPrayerZekrCategories.length + 1,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            if (index == 0) return const AzkarNotice();
            final category = kPrayerZekrCategories[index - 1];
            return _CategoryPill(
              title: category.title,
              count: category.entries.length,
              onTap: () {
                if (category.id == PrayerAzkarScreen.editableCategoryId) {
                  _openEditable(context);
                  return;
                }
                if (category.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        L.pick('«${category.title}» لسه بتتجهز — هنضيف أذكارها بنصها ', "\"${category.title}\" is still being prepared — its azkar go in with their text ") +
                        L.pick('ومصدرها قبل ما تنزل.', "and source before it ships."),
                        style: GoogleFonts.cairo(),
                      ),
                    ),
                  );
                  return;
                }
                Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => _CategoryScreen(category: category),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _CategoryPill extends StatelessWidget {
  final String title;
  final int count;
  final VoidCallback onTap;

  const _CategoryPill({
    required this.title,
    required this.count,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(26),
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [context.appSoft, context.appGround]),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: context.appPrimary, width: 1.4),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    textAlign: TextAlign.right,
                    style: GoogleFonts.cairo(
                      fontSize: 16,
                      color: context.appPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (count > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: context.appPrimary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$count',
                      style: GoogleFonts.cairo(
                        fontSize: 12,
                        color: context.appPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryScreen extends StatefulWidget {
  final PrayerZekrCategory category;

  const _CategoryScreen({required this.category});

  @override
  State<_CategoryScreen> createState() => _CategoryScreenState();
}

class _CategoryScreenState extends State<_CategoryScreen> {
  /// How many of each entry have been said, by index.
  final Map<int, int> _said = {};

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.appGround,
      appBar: AppBar(
        backgroundColor: context.appPrimary,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          widget.category.title,
          style: GoogleFonts.cairo(fontWeight: FontWeight.w600),
        ),
      ),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        itemCount: widget.category.entries.length,
        separatorBuilder: (_, _) => const SizedBox(height: 14),
        itemBuilder: (context, index) {
          final entry = widget.category.entries[index];
          final said = _said[index] ?? 0;
          final done = said >= entry.repeat;
          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.75),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: context.appPrimary.withValues(alpha: 0.35)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  entry.text,
                  textAlign: TextAlign.right,
                  style: GoogleFonts.amiri(
                    fontSize: 20,
                    height: 1.9,
                    color: context.appInk,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  entry.source,
                  textAlign: TextAlign.right,
                  style: GoogleFonts.cairo(
                    fontSize: 11.5,
                    height: 1.5,
                    color: context.appPrimary.withValues(alpha: 0.85),
                  ),
                ),
                if (entry.repeat > 1) ...[
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        '$said / ${entry.repeat}',
                        style: GoogleFonts.cairo(
                          fontSize: 13,
                          color: context.appPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 10),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: done ? Colors.grey : context.appPrimary,
                        ),
                        onPressed: done
                            ? null
                            : () => setState(
                                  () => _said[index] = said + 1,
                                ),
                        child: Text(
                          done ? L.pick('تم', "Done") : L.pick('سبّح', "Count"),
                          style: GoogleFonts.cairo(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
