import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// A drawing of the adhan screen's design, used only to render a preview image.
///
/// The real screen is native Android (AdhanActivity) because it has to open and
/// play while the app is not running, which a Flutter route cannot promise. The
/// colours, the strings and the arrangement here are the same values that file
/// uses, so the preview shows what he will see — but the running screen is the
/// native one.
class AdhanPreview extends StatelessWidget {
  final String prayer;
  final String? reciter;

  const AdhanPreview({
    super.key,
    this.prayer = 'الظهر',
    this.reciter = 'إسلام صبحي',
  });

  @override
  Widget build(BuildContext context) {
    final sentence = reciter == null
        ? 'حان الآن موعد أذان $prayer'
        : 'حان الآن موعد أذان $prayer بصوت $reciter';

    return Material(
      color: Colors.transparent,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _SkyPainter()),
          ),
          Positioned(
            top: 24,
            left: 22,
            right: 22,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xF7FFFFFF),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  const Icon(Icons.close,
                      size: 22, color: Color(0xFF6B4A34)),
                  Expanded(
                    child: Text(
                      'أذان $prayer',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.cairo(
                        fontSize: 20,
                        color: const Color(0xFF6B4A34),
                      ),
                    ),
                  ),
                  const SizedBox(width: 24),
                ],
              ),
            ),
          ),
          Center(
            child: Text(
              'الله أكبر',
              style: GoogleFonts.amiri(
                fontSize: 34,
                color: const Color(0xFFFFF3D6),
                shadows: const [
                  Shadow(color: Color(0x99000000), blurRadius: 8, offset: Offset(0, 2)),
                ],
              ),
            ),
          ),
          Positioned(
            left: 22,
            right: 22,
            bottom: 34,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xE6101B16),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      sentence,
                      textAlign: TextAlign.right,
                      style: GoogleFonts.cairo(
                        fontSize: 15,
                        color: const Color(0xFFF3E6C8),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Icon(Icons.pause_circle_filled,
                      size: 30, color: Color(0xFFFFF3D6)),
                ],
              ),
            ),
          ),
        ],
        ),
      ),
    );
  }
}

class _SkyPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final paint = Paint()..isAntiAlias = true;

    paint.shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Color(0xFF0B1F2A),
        Color(0xFF1D3B3A),
        Color(0xFF6B5A3C),
        Color(0xFFC89A5B),
      ],
      stops: [0.0, 0.45, 0.78, 1.0],
    ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), paint);
    paint.shader = null;

    // The crescent: a lit disc with a second disc punched out of it.
    paint.color = const Color(0x33FFF6DC);
    canvas.drawCircle(Offset(w * 0.78, h * 0.16), w * 0.10, paint);
    paint.color = const Color(0xFF1D3B3A);
    canvas.drawCircle(Offset(w * 0.74, h * 0.145), w * 0.09, paint);

    // The silhouette: dome, its wall, a minaret, and the ground.
    paint.color = const Color(0xFF0A1512);
    final base = h * 0.80;
    canvas.drawCircle(Offset(w * 0.30, base - h * 0.055), w * 0.115, paint);
    canvas.drawRect(
        Rect.fromLTRB(w * 0.185, base - h * 0.055, w * 0.415, h), paint);
    canvas.drawRect(
        Rect.fromLTRB(w * 0.62, base - h * 0.20, w * 0.655, h), paint);
    canvas.drawCircle(Offset(w * 0.6375, base - h * 0.205), w * 0.035, paint);
    canvas.drawRect(
        Rect.fromLTRB(w * 0.628, base - h * 0.245, w * 0.647, base - h * 0.20),
        paint);
    canvas.drawRect(Rect.fromLTRB(0, base + h * 0.02, w, h), paint);

    // A few stars, deterministic so the render is stable.
    paint.color = const Color(0x55FFF6DC);
    final rnd = math.Random(7);
    for (var i = 0; i < 40; i++) {
      final x = rnd.nextDouble() * w;
      final y = rnd.nextDouble() * h * 0.45;
      canvas.drawCircle(Offset(x, y), rnd.nextDouble() * 1.4 + 0.4, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
