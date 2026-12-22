import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

/// A quick side-by-side of the Arabic faces on the same zekr, so the marks are
/// judged from pixels rather than assumed.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const zekr =
      'يَقُولُ مِثْلَ مَا يَقُولُ المُؤَذِّنُ إِلَّا فِي (حَيَّ عَلَى الصَّلَاةِ) '
      'وَ (حَيَّ عَلَى الفَلَاحِ) فَيَقُولُ (لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ)';

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    for (final entry in {
      'Cairo': '/tmp/fonts/Cairo.ttf',
      'Amiri': '/tmp/fonts/Amiri-Regular.ttf',
      'NotoNaskhArabic': '/tmp/fonts/NotoNaskhArabic.ttf',
      'MaterialIcons':
          '/tmp/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    }.entries) {
      final file = File(entry.value);
      if (!file.existsSync()) continue;
      final bytes = await file.readAsBytes();
      final loader = FontLoader(entry.key)
        ..addFont(Future.value(ByteData.view(bytes.buffer)));
      await loader.load();
    }
  });

  testWidgets('faces', (tester) async {
    tester.view.physicalSize = const Size(390, 844) * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Container(
            color: Colors.white,
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final f in [
                  ('Amiri', GoogleFonts.amiri),
                  ('NotoNaskhArabic', GoogleFonts.notoNaskhArabic),
                  ('Cairo', GoogleFonts.cairo),
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(f.$1, style: const TextStyle(fontSize: 11)),
                        Text(
                          zekr,
                          textDirection: TextDirection.rtl,
                          style: f.$2(fontSize: 20, height: 1.9),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('renders/faces.png'),
    );
  });
}
