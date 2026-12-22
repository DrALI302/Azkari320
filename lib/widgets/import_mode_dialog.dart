import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../l10n/app_strings.dart';

enum ImportMode { merge, replace }

/// Asks the user whether an imported backup should be merged with the
/// current data or replace it entirely. Returns null if cancelled.
Future<ImportMode?> showImportModeDialog({required BuildContext context}) {
  return showDialog<ImportMode>(
    context: context,
    builder: (context) {
      final theme = Theme.of(context);
      return AlertDialog(
        icon: Icon(Icons.upload_file_rounded, color: theme.colorScheme.primary),
        title: Text(L.pick('استيراد نسخة احتياطية', "Import a backup"), textAlign: TextAlign.center),
        content: Text(
          L.pick('هل تريد دمج البيانات المستوردة مع بياناتك الحالية، أم استبدال جميع ', "Merge the imported data with your own, or replace all of your ") +
          L.pick('البيانات الحالية بها؟', "current data with it?"),
          textAlign: TextAlign.center,
          style: GoogleFonts.cairo(fontSize: 14, height: 1.6),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(L.pick('إلغاء', "Cancel")),
          ),
          OutlinedButton(
            onPressed: () => Navigator.pop(context, ImportMode.merge),
            child: Text(L.pick('دمج', "Merge")),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: theme.colorScheme.error,
            ),
            onPressed: () => Navigator.pop(context, ImportMode.replace),
            child: Text(L.pick('استبدال الكل', "Replace everything")),
          ),
        ],
      );
    },
  );
}
