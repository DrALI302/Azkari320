import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../l10n/app_strings.dart';

class ZekrFormResult {
  final String title;
  final String text;
  final int repeat;

  const ZekrFormResult({
    required this.title,
    required this.text,
    required this.repeat,
  });
}

Future<ZekrFormResult?> showZekrSheet({
  required BuildContext context,
  String? title,
  String? initialTitle,
  String? initialText,
  int? initialRepeat,
  String? confirmLabel,
  bool showRepeatField = true,
}) {
  final heading = title ?? L.pick('إضافة ذكر', "Add an entry");
  final confirm = confirmLabel ?? L.pick('إضافة', "Add");
  final titleController = TextEditingController(text: initialTitle ?? '');
  final textController = TextEditingController(text: initialText ?? '');
  final repeatController = TextEditingController(
    text: (initialRepeat ?? 1).toString(),
  );

  return showModalBottomSheet<ZekrFormResult>(
    context: context,
    isScrollControlled: true,
    builder: (context) {
      final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

      return Padding(
        padding: EdgeInsets.fromLTRB(24, 16, 24, 24 + bottomInset),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                heading,
                textAlign: TextAlign.center,
                style: GoogleFonts.cairo(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 24),
              TextField(
                controller: titleController,
                autofocus: true,
                textAlign: TextAlign.right,
                decoration: InputDecoration(
                  labelText: L.pick('عنوان الذكر', "Entry title"),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  filled: true,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: textController,
                textAlign: TextAlign.right,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: L.pick('نص الذكر', "The text"),
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  filled: true,
                ),
              ),
              if (showRepeatField) ...[
                const SizedBox(height: 16),
                TextField(
                  controller: repeatController,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.right,
                  decoration: InputDecoration(
                    labelText: L.pick('عدد التكرار', "Repeat count"),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    filled: true,
                  ),
                ),
              ],
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(L.pick('إلغاء', "Cancel")),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        final text = textController.text.trim();
                        if (text.isEmpty) return;

                        final repeat = showRepeatField
                            ? int.tryParse(repeatController.text.trim()) ?? 1
                            : (initialRepeat ?? 1);

                        Navigator.pop(
                          context,
                          ZekrFormResult(
                            title: titleController.text.trim().isEmpty
                                ? L.pick('ذكر', "entry")
                                : titleController.text.trim(),
                            text: text,
                            repeat: repeat.clamp(1, 9999),
                          ),
                        );
                      },
                      child: Text(confirm),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}
