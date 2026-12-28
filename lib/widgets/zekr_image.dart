import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n/app_strings.dart';
import 'drawn_icons.dart';

/// Turns a dhikr into a picture he can send to anyone: the app's own design,
/// Arabic, on one card, saved to a file and handed to the share sheet.
///
/// It is drawn in Flutter rather than shipped as a template image, so the card
/// is sharp at any size and the words always fit their frame.
Future<void> shareZekrAsImage(
  BuildContext context, {
  required String text,
  String title = '',
}) async {
  await showDialog<void>(
    context: context,
    barrierColor: Colors.black54,
    builder: (dialogContext) => _ZekrImageDialog(text: text, title: title),
  );
}

class _ZekrImageDialog extends StatefulWidget {
  final String text;
  final String title;

  const _ZekrImageDialog({required this.text, required this.title});

  @override
  State<_ZekrImageDialog> createState() => _ZekrImageDialogState();
}

class _ZekrImageDialogState extends State<_ZekrImageDialog> {
  final _boundaryKey = GlobalKey();
  bool _busy = false;

  Future<void> _share() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final boundary =
          _boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) throw Exception('no bytes');
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/azkari-${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(bytes.buffer.asUint8List(), flush: true);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          text: L.pick('من تطبيق أذكاري', 'From the Azkari app'),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              L.pick('مقدرتش أجهز الصورة، جرّب تاني', "Couldn't make the image, try again"),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          RepaintBoundary(
            key: _boundaryKey,
            child: ZekrImageCard(text: widget.text, title: widget.title),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  L.pick('إلغاء', 'Cancel'),
                  style: GoogleFonts.cairo(color: Colors.white),
                ),
              ),
              FilledButton.icon(
                onPressed: _busy ? null : _share,
                icon: _busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.share_rounded),
                label: Text(L.pick('مشاركة', 'Share'), style: GoogleFonts.cairo()),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The card itself. Deep green ground, gold rules, the words in Naskh, and the
/// app's name at the foot: the same palette as the rest of the app, so a shared
/// image is recognisably his app and not a screenshot of it.
class ZekrImageCard extends StatelessWidget {
  final String text;
  final String title;

  const ZekrImageCard({super.key, required this.text, this.title = ''});

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 4 / 5,
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF12401A), Color(0xFF0B2A12)],
          ),
        ),
        padding: const EdgeInsets.all(28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const CrescentIcon(color: Color(0xFFD4AF37), size: 18),
                const SizedBox(width: 8),
                Text(
                  title.isEmpty ? 'أذكاري' : title,
                  style: GoogleFonts.cairo(
                    color: const Color(0xFFD4AF37),
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(height: 1, color: const Color(0x33D4AF37)),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  child: Text(
                    text,
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.rtl,
                    style: GoogleFonts.notoNaskhArabic(
                      color: const Color(0xFFFFF8E1),
                      fontSize: 21,
                      height: 2.0,
                    ),
                  ),
                ),
              ),
            ),
            Container(height: 1, color: const Color(0x33D4AF37)),
            const SizedBox(height: 10),
            Text(
              'أذكاري — أذكار ومواقيت الصلاة',
              textAlign: TextAlign.center,
              style: GoogleFonts.cairo(
                color: const Color(0x99D4AF37),
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
