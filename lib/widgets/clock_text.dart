import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/prayer_service.dart';

/// A time written the way the app writes times, but as two runs: the digits
/// left-to-right on their own, then the marker (ص/م or AM/PM) beside them.
///
/// One Text holding "5:13 ص" is a bidirectional string, and the Arabic marker
/// beside Latin digits makes the whole run shape unpredictably - in the render
/// harness it came out as boxes. Two runs are always right, in both directions.
class ClockText extends StatelessWidget {
  final DateTime time;
  final TextStyle? style;

  const ClockText(this.time, {super.key, this.style});

  @override
  Widget build(BuildContext context) {
    final h = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final m = time.minute.toString().padLeft(2, '0');
    final base = style ??
        GoogleFonts.cairo(fontSize: 15, fontWeight: FontWeight.w600);
    // English AM/PM is wider than ص/م, so the pair has to be able to shrink
    // inside the narrow prayer cell instead of overflowing it.
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.center,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
        mainAxisSize: MainAxisSize.min,
        textDirection: TextDirection.ltr,
          children: [
            Text(
              '$h:$m',
              style: base.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 3),
            Text(formatClockMarker(time), style: base),
          ],
        ),
      ),
    );
  }
}
