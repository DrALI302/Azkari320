import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Two icons Material does not have, drawn in the same stroke weight and the
/// same 24dp box as the Material outlined icons they sit beside, so a row of
/// them still reads as one set.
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

Paint _stroke(Color color) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = 1.8
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

/// A فانوس: ring, cap, body with a waist, base, and a small drop below.
class _LanternPainter extends CustomPainter {
  final Color color;

  _LanternPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final p = _stroke(color);
    final w = size.width;
    final h = size.height;
    // Work on a 24-unit grid and scale to the box.
    final s = w / 24.0;
    double x(double v) => v * s;
    double y(double v) => v * h / 24.0;

    // Hanging ring.
    canvas.drawCircle(Offset(x(12), y(2.4)), x(1.9), p);
    // Cap: a wide shallow trapezoid over the body.
    final cap = Path()
      ..moveTo(x(6.2), y(5.6))
      ..lineTo(x(17.8), y(5.6))
      ..lineTo(x(15.4), y(8.0))
      ..lineTo(x(8.6), y(8.0))
      ..close();
    canvas.drawPath(cap, p);
    // Body: wide shoulders, a waist, then out again to the base.
    final body = Path()
      ..moveTo(x(8.6), y(8.0))
      ..lineTo(x(5.4), y(13.0))
      ..lineTo(x(6.6), y(18.8))
      ..lineTo(x(17.4), y(18.8))
      ..lineTo(x(18.6), y(13.0))
      ..lineTo(x(15.4), y(8.0));
    canvas.drawPath(body, p);
    // The flame line inside, kept short so the shape stays open.
    canvas.drawLine(Offset(x(12), y(10.4)), Offset(x(12), y(16.8)), p);
    // Base plate and the small drop under it.
    canvas.drawLine(Offset(x(5.8), y(18.8)), Offset(x(18.2), y(18.8)), p);
    canvas.drawLine(Offset(x(12), y(18.8)), Offset(x(12), y(21.2)), p);
    canvas.drawCircle(Offset(x(12), y(22.2)), x(1.2), p);
  }

  @override
  bool shouldRepaint(covariant _LanternPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// A mosque: central dome on a prayer hall, two minarets with caps.
class _MosquePainter extends CustomPainter {
  final Color color;

  _MosquePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final p = _stroke(color);
    final w = size.width;
    final h = size.height;
    final s = w / 24.0;
    double x(double v) => v * s;
    double y(double v) => v * h / 24.0;

    // Central dome.
    final dome = Path()
      ..moveTo(x(7.6), y(12.2))
      ..quadraticBezierTo(x(12), y(4.2), x(16.4), y(12.2));
    canvas.drawPath(dome, p);
    // Dome finial.
    canvas.drawLine(Offset(x(12), y(4.2)), Offset(x(12), y(2.6)), p);
    // Prayer hall under the dome, down to the ground line.
    canvas.drawLine(Offset(x(6.6), y(12.2)), Offset(x(6.6), y(19.4)), p);
    canvas.drawLine(Offset(x(17.4), y(12.2)), Offset(x(17.4), y(19.4)), p);
    canvas.drawLine(Offset(x(5.4), y(19.4)), Offset(x(18.6), y(19.4)), p);
    // Arched door.
    final door = Path()
      ..moveTo(x(10.4), y(19.4))
      ..lineTo(x(10.4), y(16.4))
      ..quadraticBezierTo(x(12), y(14.6), x(13.6), y(16.4))
      ..lineTo(x(13.6), y(19.4));
    canvas.drawPath(door, p);
    // Two minarets, each a shaft with a cap and a finial.
    for (final cx in [3.4, 20.6]) {
      canvas.drawLine(Offset(x(cx), y(19.4)), Offset(x(cx), y(9.4)), p);
      canvas.drawLine(Offset(x(cx - 1.1), y(12.6)), Offset(x(cx + 1.1), y(12.6)), p);
      final cap = Path()
        ..moveTo(x(cx - 1.1), y(9.4))
        ..lineTo(x(cx), y(6.6))
        ..lineTo(x(cx + 1.1), y(9.4));
      canvas.drawPath(cap, p);
    }
  }

  @override
  bool shouldRepaint(covariant _MosquePainter oldDelegate) =>
      oldDelegate.color != color;
}
