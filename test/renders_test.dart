import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:azkari5/data/prayer_azkar.dart';
import 'package:azkari5/l10n/app_strings.dart';
import 'package:azkari5/models/app_settings.dart';
import 'package:azkari5/screens/adhan_sound_screen.dart';
import 'package:azkari5/screens/approach_screen.dart';
import 'package:azkari5/screens/donate_screen.dart';
import 'package:azkari5/screens/fasting_screen.dart';
import 'package:azkari5/screens/menu_screen.dart';
import 'package:azkari5/screens/more_screen.dart';
import 'package:azkari5/screens/prayer_azkar_screen.dart';
import 'package:azkari5/screens/prayer_dashboard_screen.dart';
import 'package:azkari5/screens/prayer_month_screen.dart';
import 'package:azkari5/screens/settings_screen.dart';
import 'package:azkari5/models/section.dart';
import 'package:azkari5/models/zekr.dart';
import 'package:azkari5/screens/azkar_screen.dart';
import 'package:azkari5/screens/takbir_screen.dart';
import 'package:azkari5/theme/app_theme.dart';

import 'preview/adhan_preview.dart';

/// Renders each screen to a PNG at phone size, so the layout can be looked at
/// without installing the app. Run with:
///
///   flutter test --update-goldens test/renders_test.dart
///
/// The Arabic fonts are loaded from /tmp/fonts when they are there; without
/// them the test still runs but the text renders in the fallback face.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    // The app asks the Android side two questions: which of his recordings are
    // compiled in, and whether the OS will let the adhan screen open. Answer
    // them the way the personal build answers, so the renders show the real
    // list instead of a fallback.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('azkari/power'),
      (call) async {
        switch (call.method) {
          case 'personalAdhanKeys':
            return <String>['islam', 'qatami', 'jazi', 'omar'];
          case 'canUseFullScreenIntent':
            return true;
          case 'hasPersonalAdhan':
            return true;
        }
        return null;
      },
    );
    // One prayer already on one of his recordings, so the render proves the
    // names come through and not just the fallback.
    SharedPreferences.setMockInitialValues({
      'prayer_settings_v1': jsonEncode({
        'cityName': 'ملوي',
        'cityGovernorate': 'المنيا',
        'latitude': 27.7319,
        'longitude': 30.8411,
        'adhanSound': {'fajr': 'islam', 'dhuhr': 'qatami'},
        'adhanVolume': 0.9,
        'adhanFullScreen': true,
      }),
    });
    // Every Cairo face the app bundles, so a heavier weight does not fall
    // through to the test engine's placeholder font.
    final cairoFiles = [
      'assets/google_fonts/Cairo-Regular.ttf',
      'assets/google_fonts/Cairo-Medium.ttf',
      'assets/google_fonts/Cairo-SemiBold.ttf',
      'assets/google_fonts/Cairo-Bold.ttf',
    ];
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
    final cairoLoader = FontLoader('Cairo');
    for (final path in cairoFiles) {
      final file = File(path);
      if (!file.existsSync()) continue;
      final bytes = await file.readAsBytes();
      cairoLoader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await cairoLoader.load();
  });

  Future<void> render(
    WidgetTester tester,
    String name,
    Widget child, {
    Size size = const Size(390, 844),
    bool dark = false,
    double pixelRatio = 3,
  }) async {
    tester.view.physicalSize = size * pixelRatio;
    tester.view.devicePixelRatio = pixelRatio;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        home: child,
      ),
    );
    // Screens that load from storage need a few frames; pumpAndSettle would
    // never finish while a progress indicator is spinning.
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('renders/$name.png'),
    );
  }

  testWidgets('home grid', (tester) async {
    await render(
      tester,
      '01-home',
      MenuScreen(settings: const AppSettings(), onSettingsChanged: (_) {}),
    );
  });

  testWidgets('prayer azkar index', (tester) async {
    await render(tester, '02-prayer-azkar', const PrayerAzkarScreen());
  });

  testWidgets('one azkar category, open', (tester) async {
    await render(tester, '02b-azkar-category', const PrayerAzkarScreen());
    // Open the first category, the way he would.
    await tester.tap(find.text('أذكار الأذان').first);
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('renders/02b-azkar-category.png'),
    );
  });

  testWidgets('approach times', (tester) async {
    await render(tester, '03-approach', const ApproachScreen());
  });

  testWidgets('settings root', (tester) async {
    await render(
      tester,
      '04-settings',
      SettingsScreen(settings: const AppSettings(), onSettingsChanged: (_) {}),
    );
  });

  testWidgets('adhan sound', (tester) async {
    await render(tester, '08-adhan-sound', const AdhanSoundScreen());
  });

  testWidgets('takbir', (tester) async {
    await render(tester, '10-takbir', const TakbirScreen());
  });

  testWidgets('more', (tester) async {
    await render(
      tester,
      '05-more',
      MoreScreen(settings: const AppSettings(), onSettingsChanged: (_) {}),
    );
  });

  testWidgets('fasting', (tester) async {
    await render(tester, '06-fasting', const FastingScreen());
  });

  // The adhan screen itself is native Android; this is a drawing of its design
  // from the same values that file uses.
  testWidgets('adhan screen design', (tester) async {
    await render(tester, '07-adhan', const AdhanPreview());
  });

  testWidgets('adhan screen at night', (tester) async {
    await render(tester, '07b-adhan-night',
        const AdhanPreview(prayer: 'العشاء', reciter: 'عمر هشام'));
  });

  testWidgets('after-prayer azkar, one entry edited', (tester) async {
    // أذكار بعد الصلاة is his to edit, so this render seeds a real section the
    // way the app does, edits one entry, and shows the edited copy on screen.
    final source = kPrayerZekrCategories
        .firstWhere((c) => c.id == PrayerAzkarScreen.editableCategoryId);
    final section = Section(
      id: 'render-after-prayer',
      name: PrayerAzkarScreen.editableSectionName,
      azkar: [
        for (final e in source.entries)
          Zekr(
            id: 'z${e.hashCode}',
            title: 'أذكار بعد الصلاة',
            text: e.source.isEmpty ? e.text : '${e.text}\n\n${e.source}',
            repeat: e.repeat,
          ),
      ],
    );
    // The edit: his own line on the first entry.
    section.azkar.first.text =
        '${section.azkar.first.text}\n\n[زيادة من عندي] اللهم تقبل.';
    SharedPreferences.setMockInitialValues({
      'prayer_settings_v1': jsonEncode({
        'cityName': 'ملوي',
        'cityGovernorate': 'المنيا',
        'latitude': 27.7319,
        'longitude': 30.8411,
        'adhanSound': {'fajr': 'islam', 'dhuhr': 'qatami'},
        'adhanVolume': 0.9,
        'adhanFullScreen': true,
      }),
      'sections_v2': jsonEncode([section.toJson()]),
    });
    await render(
      tester,
      '10b-after-prayer',
      AzkarScreen(sectionId: section.id, settings: const AppSettings()),
    );
  });

  testWidgets('prayer month table', (tester) async {
    await render(tester, '11-month-table', const PrayerMonthScreen());
  });

  testWidgets('donate', (tester) async {
    await render(
      tester,
      '12-donate',
      DonateScreen(onShare: () {}, onRate: () {}),
    );
  });

  testWidgets('prayer month table, hijri', (tester) async {
    await render(tester, '11b-month-hijri', const PrayerMonthScreen());
    await tester.tap(find.text('تقويم هجري'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('renders/11b-month-hijri.png'),
    );
  });

  testWidgets('salawat reminder settings, after removing the two rows', (tester) async {
    await render(
      tester,
      '04b-salawat',
      SettingsScreen(settings: const AppSettings(), onSettingsChanged: (_) {}),
    );
    // Scroll down to the الصلاة على النبي block, where the two removed rows
    // used to sit.
    for (var i = 0;
        i < 14 && find.text('عدد التكرارات').evaluate().isEmpty;
        i++) {
      await tester.drag(find.byType(Scaffold).first, const Offset(0, -320));
      await tester.pump(const Duration(milliseconds: 120));
    }
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('renders/04b-salawat.png'),
    );
  });

  testWidgets('home grid, dark theme', (tester) async {
    await render(
      tester,
      '01b-home-dark',
      MenuScreen(settings: const AppSettings(), onSettingsChanged: (_) {}),
      dark: true,
    );
  });

  testWidgets('more, dark theme', (tester) async {
    await render(
      tester,
      '05b-more-dark',
      MoreScreen(settings: const AppSettings(), onSettingsChanged: (_) {}),
      dark: true,
    );
  });


  testWidgets('prayer times, English', (tester) async {
    L.lang = AppLanguage.en;
    await render(
      tester,
      '03b-prayer-en',
      PrayerDashboardScreen(onContinue: () {}, continueLabel: 'Menu'),
    );
    L.lang = AppLanguage.ar;
  });

  testWidgets('prayer times, Urdu (right to left)', (tester) async {
    L.lang = AppLanguage.ur;
    await render(
      tester,
      '03c-prayer-ur',
      Directionality(
        textDirection: TextDirection.rtl,
        child: PrayerDashboardScreen(onContinue: () {}, continueLabel: 'مینو'),
      ),
    );
    L.lang = AppLanguage.ar;
  });

  testWidgets('prayer times, Arabic', (tester) async {
    L.lang = AppLanguage.ar;
    // The app runs right to left in Arabic; the golden has to say so, or it
    // shows a mirror of the real screen.
    await render(
      tester,
      '03-prayer',
      Directionality(
        textDirection: TextDirection.rtl,
        child: PrayerDashboardScreen(
            onContinue: () {}, continueLabel: 'القائمة'),
      ),
    );
  });

  // Store screenshots: 450x800 exactly, one device pixel per CSS pixel, Arabic.
  for (final shot in <(String, Widget)>[
    (
      'store-1-prayer',
      Directionality(
        textDirection: TextDirection.rtl,
        child: PrayerDashboardScreen(
            onContinue: () {}, continueLabel: 'القائمة'),
      )
    ),
    ('store-2-month', const PrayerMonthScreen()),
    ('store-3-azkar', const PrayerAzkarScreen()),
    ('store-4-more', MoreScreen(settings: const AppSettings(), onSettingsChanged: (_) {})),
    ('store-5-settings', SettingsScreen(settings: const AppSettings(), onSettingsChanged: (_) {})),
  ]) {
    testWidgets('store shot ${shot.$1}', (tester) async {
      L.lang = AppLanguage.ar;
      await render(
        tester,
        shot.$1,
        shot.$2,
        size: const Size(450, 800),
        pixelRatio: 1,
      );
    });
  }
}
