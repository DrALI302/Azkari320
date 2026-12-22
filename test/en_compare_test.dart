import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:azkari5/l10n/app_strings.dart';
import 'package:azkari5/models/app_settings.dart';
import 'package:azkari5/screens/menu_screen.dart';
import 'package:azkari5/screens/more_screen.dart';
import 'package:azkari5/screens/prayer_dashboard_screen.dart';
import 'package:azkari5/screens/settings_screen.dart';
import 'package:azkari5/theme/app_theme.dart';

/// Renders the same screens in Arabic and in English so the two can be put
/// side by side: the words change, the arrangement must not.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('azkari/power'), (call) async {
      switch (call.method) {
        case 'personalAdhanKeys':
          return <String>['islam', 'qatami', 'jazi', 'omar'];
        case 'canUseFullScreenIntent':
          return true;
        case 'hasPersonalAdhan':
          return true;
      }
      return null;
    });
    SharedPreferences.setMockInitialValues({});
    final loader = FontLoader('Cairo');
    for (final path in [
      'assets/google_fonts/Cairo-Regular.ttf',
      'assets/google_fonts/Cairo-Medium.ttf',
      'assets/google_fonts/Cairo-SemiBold.ttf',
      'assets/google_fonts/Cairo-Bold.ttf',
    ]) {
      final file = File(path);
      if (!file.existsSync()) continue;
      final bytes = await file.readAsBytes();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
    for (final entry in {
      'Amiri': '/tmp/fonts/Amiri-Regular.ttf',
      'MaterialIcons':
          '/tmp/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    }.entries) {
      final file = File(entry.value);
      if (!file.existsSync()) continue;
      final bytes = await file.readAsBytes();
      final l = FontLoader(entry.key)
        ..addFont(Future.value(ByteData.view(bytes.buffer)));
      await l.load();
    }
  });

  Future<void> shot(WidgetTester tester, String name, Widget child,
      {Size size = const Size(390, 844)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        // The app pins the layout to left-to-right for both languages, so the
        // harness has to do the same or it renders a mirror of the real app.
        builder: (context, widget) => Directionality(
          textDirection: TextDirection.ltr,
          child: widget ?? const SizedBox.shrink(),
        ),
        home: child,
      ),
    );
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    await expectLater(
        find.byType(MaterialApp), matchesGoldenFile('renders/$name.png'));
  }

  testWidgets('home ar', (tester) async {
    L.lang = AppLanguage.ar;
    await shot(tester, 'cmp-01-home-ar',
        MenuScreen(settings: const AppSettings(), onSettingsChanged: (_) {}));
  });

  testWidgets('home en', (tester) async {
    L.lang = AppLanguage.en;
    await shot(tester, 'cmp-02-home-en',
        MenuScreen(settings: const AppSettings(), onSettingsChanged: (_) {}));
  });

  testWidgets('settings en', (tester) async {
    L.lang = AppLanguage.en;
    await shot(tester, 'cmp-03-settings-en',
        SettingsScreen(settings: const AppSettings(), onSettingsChanged: (_) {}));
  });

  testWidgets('more en', (tester) async {
    L.lang = AppLanguage.en;
    await shot(tester, 'cmp-04-more-en',
        MoreScreen(settings: const AppSettings(), onSettingsChanged: (_) {}));
  });

  testWidgets('prayer ar', (tester) async {
    L.lang = AppLanguage.ar;
    await shot(tester, 'cmp-06-prayer-ar', PrayerDashboardScreen(onContinue: () {}));
  });

  testWidgets('prayer en', (tester) async {
    L.lang = AppLanguage.en;
    await shot(tester, 'cmp-05-prayer-en', PrayerDashboardScreen(onContinue: () {}));
  });
}
