import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';

import '../data/situational_azkar.dart';
import '../l10n/app_strings.dart';

/// The situations, and the dhikr for the one he is in.
class SituationalScreen extends StatelessWidget {
  const SituationalScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(L.pick('أذكار المواقف', 'Adhkar for the moment')),
        backgroundColor: theme.colorScheme.primary,
        foregroundColor: Colors.white,
      ),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: SituationalAzkar.all.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final situation = SituationalAzkar.all[index];
          return Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: theme.colorScheme.primary.withValues(alpha: 0.25)),
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              leading: CircleAvatar(
                radius: 24,
                backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.12),
                child: Icon(situation.icon, color: theme.colorScheme.primary),
              ),
              title: Text(
                situation.title,
                style: GoogleFonts.cairo(fontWeight: FontWeight.bold, fontSize: 17),
              ),
              subtitle: Text(
                situation.subtitle,
                style: GoogleFonts.cairo(fontSize: 13, color: theme.hintColor),
              ),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (_) => SituationDetailScreen(situation: situation),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// One situation: the adhkar, each with its own counter that resets when the
/// screen closes. Nothing is stored, because these are read once, in the
/// moment, and not a daily track to keep.
class SituationDetailScreen extends StatefulWidget {
  final Situation situation;

  const SituationDetailScreen({super.key, required this.situation});

  @override
  State<SituationDetailScreen> createState() => _SituationDetailScreenState();
}

class _SituationDetailScreenState extends State<SituationDetailScreen> {
  late List<int> _remaining;

  @override
  void initState() {
    super.initState();
    _remaining = widget.situation.azkar.map((z) => z.repeat).toList();
  }

  void _tap(int index) {
    if (_remaining[index] <= 0) return;
    setState(() => _remaining[index]--);
  }

  Future<void> _share(SituationZekr zekr) async {
    await SharePlus.instance.share(
      ShareParams(text: '${zekr.text}\n\n${L.pick('من تطبيق أذكاري', 'From the Azkari app')}'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final density = MediaQuery.of(context).textScaleFactor;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.situation.title),
        backgroundColor: theme.colorScheme.primary,
        foregroundColor: Colors.white,
      ),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        itemCount: widget.situation.azkar.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final zekr = widget.situation.azkar[index];
          final left = _remaining[index];
          final done = left <= 0;
          return Card(
            elevation: 0,
            color: done
                ? theme.colorScheme.primary.withValues(alpha: 0.08)
                : theme.cardColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(
                color: done
                    ? theme.colorScheme.primary.withValues(alpha: 0.5)
                    : theme.dividerColor,
              ),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => _tap(index),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      zekr.text,
                      textDirection: TextDirection.rtl,
                      style: GoogleFonts.notoNaskhArabic(
                        fontSize: 20 * density.clamp(0.9, 1.3),
                        height: 1.9,
                      ),
                    ),
                    if (zekr.note.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        zekr.note,
                        style: GoogleFonts.cairo(
                          fontSize: 12,
                          color: theme.hintColor,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        if (done || zekr.repeat > 1)
                          Container(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              done ? L.pick('تم', 'Done') : '$left / ${zekr.repeat}',
                              style: GoogleFonts.cairo(
                                fontWeight: FontWeight.bold,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ),
                        const Spacer(),
                        IconButton(
                          tooltip: L.pick('مشاركة', 'Share'),
                          onPressed: () => _share(zekr),
                          icon: const Icon(Icons.share_rounded),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
