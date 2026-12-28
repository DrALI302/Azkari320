import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Icons Material does not have, drawn in the same stroke weight and the same
/// 24dp box as the Material outlined icons they sit beside, so a row of them
/// still reads as one set.

/// A فانوس: ring, cap, body with a waist, base, and a small drop below.
class LanternIcon extends StatelessWidget {
  final Color color;
  final double size;

  const LanternIcon({super.key, required this.color, this.size = 24});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _LanternPainter(color)),
    );
  }
}

class MosqueIcon extends StatelessWidget {
  final Color color;
  final double size;

  const MosqueIcon({super.key, required this.color, this.size = 24});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _MosquePainter(color)),
    );
  }
}

/// A سبحة: a ring of beads with the imam bead and its tassel. Chosen for the
/// situations and the tasbeeh because a string of beads cannot be read as
/// anything else.
class PrayerBeadsIcon extends StatelessWidget {
  final Color color;
  final double size;

  const PrayerBeadsIcon({super.key, required this.color, this.size = 24});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _BeadsPainter(color)),
    );
  }
}

/// The Kaaba: the cube with its band and door, for the qibla.
class KaabaIcon extends StatelessWidget {
  final Color color;
  final double size;

  const KaabaIcon({super.key, required this.color, this.size = 24});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _KaabaPainter(color)),
    );
  }
}

/// A crescent, drawn as one shape (a disc with a disc subtracted) rather than
/// a star and a moon, for headings and the share card.
class CrescentIcon extends StatelessWidget {
  final Color color;
  final double size;

  const CrescentIcon({super.key, required this.color, this.size = 24});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _CrescentPainter(color)),
    );
  }
}

Paint _stroke(Color color) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = 1.8
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

Paint _fill(Color color) => Paint()
  ..color = color
  ..style = PaintingStyle.fill;

class _LanternPainter extends CustomPainter {
  final Color color;
  _LanternPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final p = _stroke(color);
    final w = size.width;
    final h = size.height;

    // The ring it hangs from.
    canvas.drawCircle(Offset(w * 0.5, h * 0.11), w * 0.055, p);

    // A pointed cap.
    final cap = Path()
      ..moveTo(w * 0.5, h * 0.16)
      ..lineTo(w * 0.62, h * 0.27)
      ..lineTo(w * 0.38, h * 0.27)
      ..close();
    canvas.drawPath(cap, p);

    // The body: shoulders, a waist, and a foot, with two ribs across it.
    final body = Path()
      ..moveTo(w * 0.36, h * 0.29)
      ..lineTo(w * 0.64, h * 0.29)
      ..lineTo(w * 0.60, h * 0.74)
      ..lineTo(w * 0.40, h * 0.74)
      ..close();
    canvas.drawPath(body, p);
    canvas.drawLine(Offset(w * 0.38, h * 0.44), Offset(w * 0.62, h * 0.44), p);
    canvas.drawLine(Offset(w * 0.39, h * 0.60), Offset(w * 0.61, h * 0.60), p);
    canvas.drawLine(Offset(w * 0.5, h * 0.29), Offset(w * 0.5, h * 0.74), p);

    // The foot and a small drop under it.
    canvas.drawLine(Offset(w * 0.42, h * 0.79), Offset(w * 0.58, h * 0.79), p);
    canvas.drawLine(Offset(w * 0.5, h * 0.79), Offset(w * 0.5, h * 0.88), p);
  }

  @override
  bool shouldRepaint(covariant _LanternPainter old) => old.color != color;
}

class _MosquePainter extends CustomPainter {
  final Color color;
  _MosquePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final p = _stroke(color);
    final w = size.width;
    final h = size.height;

    // The prayer hall: a wide body with a rounded dome on top.
    final body = Rect.fromLTWH(w * 0.24, h * 0.46, w * 0.52, h * 0.36);
    canvas.drawRect(body, p);
    canvas.drawArc(
      Rect.fromLTWH(w * 0.24, h * 0.24, w * 0.52, h * 0.44),
      3.1415926,
      3.1415926,
      false,
      p,
    );

    // A crescent finial on the dome, so the shape reads as a mosque and not a
    // rounded building.
    final c = Offset(w * 0.5, h * 0.20);
    final r = w * 0.045;
    final outer = Path()..addOval(Rect.fromCircle(center: c, radius: r));
    final bite = Path()
      ..addOval(Rect.fromCircle(
        center: Offset(c.dx + r * 0.6, c.dy - r * 0.25),
        radius: r * 0.9,
      ));
    canvas.drawPath(Path.combine(PathOperation.difference, outer, bite), _fill(color));

    // The door, an arch in the middle of the wall.
    canvas.drawArc(
      Rect.fromLTWH(w * 0.42, h * 0.62, w * 0.16, h * 0.40),
      3.1415926,
      3.1415926,
      false,
      p,
    );
    canvas.drawLine(Offset(w * 0.42, h * 0.72), Offset(w * 0.42, h * 0.82), p);
    canvas.drawLine(Offset(w * 0.58, h * 0.72), Offset(w * 0.58, h * 0.82), p);

    // Two short minarets, drawn as filled stems with a cap each.
    for (final x in [w * 0.14, w * 0.86]) {
      canvas.drawRect(Rect.fromLTWH(x - w * 0.025, h * 0.34, w * 0.05, h * 0.48), _fill(color));
      canvas.drawCircle(Offset(x, h * 0.29), w * 0.045, _fill(color));
    }

    // The ground.
    canvas.drawLine(Offset(w * 0.08, h * 0.82), Offset(w * 0.92, h * 0.82), p);
  }

  @override
  bool shouldRepaint(covariant _MosquePainter old) => old.color != color;
}

class _BeadsPainter extends CustomPainter {
  final Color color;
  _BeadsPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final c = Offset(w * 0.5, h * 0.52);
    final r = w * 0.30;
    final bead = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    // Eleven beads around the ring, leaving a gap at the top for the imam.
    const count = 11;
    for (var i = 0; i < count; i++) {
      final angle = (2 * math.pi * i / count) + 0.55;
      final centre = Offset(
        c.dx + r * 0.98 * _cos(angle),
        c.dy + r * 0.98 * _sin(angle),
      );
      canvas.drawCircle(centre, w * 0.055, bead);
    }
    // The string, drawn behind the beads' gaps.
    canvas.drawCircle(c, r, _stroke(color)..strokeWidth = 1.2);

    // The imam bead at the top, then the tassel.
    canvas.drawCircle(Offset(c.dx, h * 0.16), w * 0.075, bead);
    canvas.drawLine(Offset(c.dx, h * 0.235), Offset(c.dx, h * 0.33), _stroke(color));
    canvas.drawCircle(Offset(c.dx, h * 0.38), w * 0.035, bead);
  }

  double _cos(double a) => math.cos(a);
  double _sin(double a) => math.sin(a);

  @override
  bool shouldRepaint(covariant _BeadsPainter old) => old.color != color;
}

class _KaabaPainter extends CustomPainter {
  final Color color;
  _KaabaPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final p = _stroke(color);
    final w = size.width;
    final h = size.height;
    // the cube, drawn a little taller than wide
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.26, h * 0.24, w * 0.48, h * 0.58),
        Radius.circular(w * 0.03),
      ),
      p,
    );
    // the band (الحزام)
    canvas.drawLine(Offset(w * 0.26, h * 0.38), Offset(w * 0.74, h * 0.38), p);
    // the door
    canvas.drawRect(
      Rect.fromLTWH(w * 0.56, h * 0.52, w * 0.12, h * 0.30),
      p,
    );
    // the ground
    canvas.drawLine(Offset(w * 0.14, h * 0.86), Offset(w * 0.86, h * 0.86), p);
  }

  @override
  bool shouldRepaint(covariant _KaabaPainter old) => old.color != color;
}

class _CrescentPainter extends CustomPainter {
  final Color color;
  _CrescentPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final r = w * 0.34;
    final c = Offset(w * 0.46, h * 0.52);
    final outer = Path()
      ..addOval(Rect.fromCircle(center: c, radius: r));
    final bite = Path()
      ..addOval(Rect.fromCircle(
        center: Offset(c.dx + r * 0.55, c.dy - r * 0.22),
        radius: r * 0.92,
      ));
    canvas.drawPath(
      Path.combine(PathOperation.difference, outer, bite),
      _fill(color),
    );
  }

  @override
  bool shouldRepaint(covariant _CrescentPainter old) => old.color != color;
}
