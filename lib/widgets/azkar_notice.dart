import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../l10n/app_strings.dart';

/// Said once at the top of an azkar screen, in the reader's own language, when
/// the interface is not in Arabic: the azkar text below is Arabic, as it was
/// sourced, and no translation is being offered.
///
/// Nothing shows in Arabic, where the point is obvious.
class AzkarNotice extends StatelessWidget {
  const AzkarNotice({super.key});

  @override
  Widget build(BuildContext context) {
    if (L.isArabic) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 10, 14, 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.translate_rounded, size: 18, color: scheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              L.azkarNotice,
              style: GoogleFonts.cairo(
                fontSize: 11.5,
                height: 1.5,
                color: scheme.onSurface.withValues(alpha: 0.8),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
