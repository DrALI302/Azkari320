import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../data/prayer_azkar.dart';

/// The colours the prayer-azkar section shares with the home grid.
const _terracotta = Color(0xFFB45B3E);
const _ground = [Color(0xFFF6EEDC), Color(0xFFEFE1C4)];
const _pill = [Color(0xFFF3DDA9), Color(0xFFE4C387)];
const _ink = Color(0xFF7A4132);

/// أذكار الصلاة: the categories index, a full-width pill per category, then the
/// azkar of the chosen one with a counter and the source under each.
class PrayerAzkarScreen extends StatelessWidget {
  const PrayerAzkarScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _ground.first,
      appBar: AppBar(
        backgroundColor: _terracotta,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          'أذكار الصلاة',
          style: GoogleFonts.cairo(fontWeight: FontWeight.w600),
        ),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: _ground,
          ),
        ),
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
          itemCount: kPrayerZekrCategories.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final category = kPrayerZekrCategories[index];
            return _CategoryPill(
              title: category.title,
              count: category.entries.length,
              onTap: () {
                if (category.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        '«${category.title}» لسه بتتجهز — هنضيف أذكارها بنصها '
                        'ومصدرها قبل ما تنزل.',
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
            gradient: const LinearGradient(colors: _pill),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: _ink, width: 1.4),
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
                      color: _ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (count > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: _ink.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$count',
                      style: GoogleFonts.cairo(
                        fontSize: 12,
                        color: _ink,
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
      backgroundColor: _ground.first,
      appBar: AppBar(
        backgroundColor: _terracotta,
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
              border: Border.all(color: _ink.withValues(alpha: 0.35)),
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
                    color: const Color(0xFF2F2A20),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  entry.source,
                  textAlign: TextAlign.right,
                  style: GoogleFonts.cairo(
                    fontSize: 11.5,
                    height: 1.5,
                    color: _ink.withValues(alpha: 0.85),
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
                          color: _ink,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 10),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: done ? Colors.grey : _terracotta,
                        ),
                        onPressed: done
                            ? null
                            : () => setState(
                                  () => _said[index] = said + 1,
                                ),
                        child: Text(
                          done ? 'تم' : 'سبّح',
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
