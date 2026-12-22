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
              child: CustomPaint(painter: _SkyPainter(prayer)),
            ),
            Positioned(
              top: 24,
              left: 22,
              right: 22,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xF7FFFFFF),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.close,
                        size: 22, color: Color(0xFF1B5E20)),
                    Expanded(
                      child: Text(
                        'أذان $prayer',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.cairo(
                          fontSize: 20,
                          color: const Color(0xFF1B5E20),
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
                  color: const Color(0xFFFFFDF5),
                  shadows: const [
                    Shadow(
                        color: Color(0x99000000),
                        blurRadius: 10,
                        offset: Offset(0, 2)),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 22,
              right: 22,
              bottom: 34,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xCC0B1A12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        sentence,
                        textAlign: TextAlign.right,
                        style: GoogleFonts.cairo(
                          fontSize: 14.5,
                          color: const Color(0xFFF3F6EE),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Icon(Icons.pause_circle_filled,
                        size: 30, color: Color(0xFFFFFDF5)),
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

/// The sky for each prayer. Dawn is cold blue warming to rose, noon is a clean
/// bright blue with the sun high, afternoon is soft and golden, sunset is deep
/// orange, and the two night prayers are a dark sky with stars and a crescent.
class _Sky {
  final List<Color> colors;
  final List<double> stops;
  final bool night;
  final bool sun;
  final bool crescent;

  const _Sky(this.colors, this.stops,
      {this.night = false, this.sun = false, this.crescent = false});
}

const Map<String, _Sky> _skies = {
  'الفجر': _Sky(
    [Color(0xFF101B33), Color(0xFF3A3F6B), Color(0xFF8A6A8E), Color(0xFFE0A177)],
    [0.0, 0.45, 0.75, 1.0],
    crescent: true,
  ),
  'الشروق': _Sky(
    [Color(0xFF2A2E52), Color(0xFFB4653F), Color(0xFFE9A05A), Color(0xFFF7D9A0)],
    [0.0, 0.4, 0.7, 1.0],
    sun: true,
  ),
  'الظهر': _Sky(
    [Color(0xFF2E7EC4), Color(0xFF63A9DD), Color(0xFFA8CFEA), Color(0xFFE6F1F8)],
    [0.0, 0.45, 0.75, 1.0],
    sun: true,
  ),
  'العصر': _Sky(
    [Color(0xFF3F6FA0), Color(0xFF8FA9BC), Color(0xFFE0C48A), Color(0xFFF3E2BC)],
    [0.0, 0.45, 0.75, 1.0],
    sun: true,
  ),
  'المغرب': _Sky(
    [Color(0xFF2B2A52), Color(0xFF8E4436), Color(0xFFD9762F), Color(0xFFF4B45E)],
    [0.0, 0.42, 0.72, 1.0],
    sun: true,
  ),
  'العشاء': _Sky(
    [Color(0xFF060F1C), Color(0xFF0E2033), Color(0xFF17324A), Color(0xFF2A4A5E)],
    [0.0, 0.45, 0.78, 1.0],
    night: true,
    crescent: true,
  ),
};

class _SkyPainter extends CustomPainter {
  final String prayer;

  _SkyPainter(this.prayer);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final sky = _skies[prayer] ?? _skies['الظهر']!;
    final paint = Paint()..isAntiAlias = true;

    paint.shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: sky.colors,
      stops: sky.stops,
    ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), paint);
    paint.shader = null;

    if (sky.sun) {
      // A soft glow and a small disc: low near the horizon at sunrise and
      // sunset, high and small at noon.
      final low = prayer == 'الشروق' || prayer == 'المغرب' || prayer == 'العصر';
      final centre = Offset(w * 0.72, low ? h * 0.58 : h * 0.22);
      final radius = low ? w * 0.085 : w * 0.055;
      paint.shader = RadialGradient(
        colors: [
          const Color(0xFFFFF3C4).withValues(alpha: 0.55),
          const Color(0xFFFFF3C4).withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: centre, radius: radius * 4.5));
      canvas.drawCircle(centre, radius * 4.5, paint);
      paint.shader = null;
      paint.color = const Color(0xFFFFF6D8);
      canvas.drawCircle(centre, radius, paint);
    }

    if (sky.crescent) {
      // A crescent drawn as one shape — a disc with a second disc subtracted —
      // so it reads as a moon rather than two overlapping circles.
      final c = Offset(w * 0.76, h * 0.17);
      final r = w * 0.085;
      final outer = Path()
        ..addOval(Rect.fromCircle(center: c, radius: r));
      final bite = Path()
        ..addOval(Rect.fromCircle(
            center: c.translate(r * 0.55, -r * 0.28), radius: r * 0.92));
      final crescent = Path.combine(PathOperation.difference, outer, bite);
      paint.color = const Color(0xFFFFF6DC);
      canvas.drawPath(crescent, paint);
    }

    if (sky.night) {
      paint.color = const Color(0x88FFF6DC);
      final rnd = math.Random(11);
      for (var i = 0; i < 70; i++) {
        final x = rnd.nextDouble() * w;
        final y = rnd.nextDouble() * h * 0.5;
        canvas.drawCircle(Offset(x, y), rnd.nextDouble() * 1.5 + 0.4, paint);
      }
    }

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
  }

  @override
  bool shouldRepaint(covariant _SkyPainter oldDelegate) =>
      oldDelegate.prayer != prayer;
}
