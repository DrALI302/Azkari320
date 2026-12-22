import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_strings.dart';
import '../models/app_settings.dart';
import '../theme/app_theme.dart';
import 'home_screen.dart';
import 'mushaf_screen.dart';
import 'prayer_azkar_screen.dart';
import 'qibla_screen.dart';
import 'tasbeeh_hub_screen.dart';
import 'tasbeeh_screen.dart';
import 'prayer_dashboard_screen.dart';
import 'donate_screen.dart';
import 'salawat_screen.dart';
import 'settings_screen.dart';

/// The colours of the home grid: a warm gold ground, tiles a shade lighter,
/// and one deep maroon for the borders, the icons and the labels.
class HomePalette {
  static List<Color> ground(BuildContext c) => [
        c.appSoft,
        c.appGround,
        c.appSoft,
      ];
  static List<Color> tile(BuildContext c) => [c.appCard, c.appSoft];
  static Color ink(BuildContext c) => c.appPrimary;
  static Color header(BuildContext c) => c.appPrimary;
}

/// The home menu: a grid of labelled tiles, one per thing the app really does,
/// in the order he arranged them.
class MenuScreen extends StatelessWidget {
  final AppSettings settings;
  final ValueChanged<AppSettings> onSettingsChanged;

  /// Back from the grid goes to the prayer-times screen rather than closing
  /// the app, so the grid behaves like any other screen in the stack.
  final VoidCallback? onBack;

  const MenuScreen({
    super.key,
    required this.settings,
    required this.onSettingsChanged,
    this.onBack,
  });

  static const _packageId = 'com.drali302.azkari';

  Future<void> _shareApp() async {
    await SharePlus.instance.share(
      ShareParams(
        text: '${L.pick('تطبيق أذكاري — أذكار الصباح والمساء والنوم، مواقيت الصلاة، المصحف، والعدادات.', 'Azkari — the morning, evening and sleep azkar, prayer times, the mushaf and the counters.')}\n'
            'https://play.google.com/store/apps/details?id=$_packageId',
      ),
    );
  }

  /// The rating link has to work on whatever store installed the app. Play is
  /// tried first because it is the one that answers `market://`; on a phone
  /// without Play (an AppGallery install) both fail, and the app then says so
  /// in plain words instead of leaving a dead button.
  Future<void> _rateApp(BuildContext context) async {
    final market = Uri.parse('market://details?id=$_packageId');
    final web =
        Uri.parse('https://play.google.com/store/apps/details?id=$_packageId');
    try {
      if (await launchUrl(market, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // No Play Store app: fall through to the web page.
    }
    try {
      if (await launchUrl(web, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // No store answered.
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(L.t('home.rateNoStore')),
          duration: const Duration(seconds: 4),
        ),
      );
  }

  void _push(BuildContext context, Widget page) {
    Navigator.push<void>(context, MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final tiles = <_MenuTile>[
      _MenuTile(
        label: L.t('home.prayerTimes'),
        icon: Icons.mosque_rounded,
        onTap: () => _push(
          context,
          PrayerDashboardScreen(
            continueLabel: L.pick('رجوع', "Back"),
            onContinue: () => Navigator.pop(context),
          ),
        ),
      ),
      _MenuTile(
        label: L.t('home.qibla'),
        icon: Icons.explore_rounded,
        onTap: () => _push(context, const QiblaScreen()),
      ),
      _MenuTile(
        label: L.t('home.donate'),
        icon: Icons.handshake_rounded,
        onTap: () => _push(
          context,
          DonateScreen(
            onShare: _shareApp,
            onRate: () => _rateApp(context),
          ),
        ),
      ),
      _MenuTile(
        label: L.t('home.digitalTasbeeh'),
        icon: Icons.touch_app_rounded,
        onTap: () => _push(context, const TasbeehScreen()),
      ),
      _MenuTile(
        label: L.t('home.quranSeal'),
        icon: Icons.book_rounded,
        onTap: () => _push(context, const MushafScreen()),
      ),
      _MenuTile(
        label: L.t('home.muslimAzkar'),
        icon: Icons.menu_book_rounded,
        onTap: () => _push(
          context,
          HomeScreen(
            settings: settings,
            onSettingsChanged: onSettingsChanged,
          ),
        ),
      ),
      _MenuTile(
        label: L.t('home.share'),
        icon: Icons.share_rounded,
        onTap: _shareApp,
      ),
      _MenuTile(
        label: L.t('home.salawat'),
        icon: Icons.volunteer_activism_rounded,
        onTap: () => _push(context, const SalawatScreen()),
      ),
      _MenuTile(
        label: L.t('home.prayerAzkar'),
        icon: Icons.auto_stories_rounded,
        onTap: () => _push(context, const PrayerAzkarScreen()),
      ),
      _MenuTile(
        label: L.t('home.rate'),
        icon: Icons.star_rounded,
        onTap: () => _rateApp(context),
      ),
      _MenuTile(
        label: L.t('home.tasbeeh'),
        icon: Icons.radio_button_checked_rounded,
        onTap: () => _push(context, const TasbeehHubScreen()),
      ),
      _MenuTile(
        label: L.t('home.settings'),
        icon: Icons.settings_rounded,
        onTap: () => _push(
          context,
          SettingsScreen(
            settings: settings,
            onSettingsChanged: onSettingsChanged,
          ),
        ),
      ),
    ];

    return PopScope(
      canPop: onBack == null,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        onBack?.call();
      },
      child: Scaffold(
        extendBodyBehindAppBar: false,
        appBar: AppBar(
          title: Text(L.t('app.name')),
          backgroundColor: HomePalette.header(context),
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        body: Stack(
          children: [
            const Positioned.fill(child: _HomeGround()),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth > 600 ? 4 : 3;
                  return GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      mainAxisSpacing: 18,
                      crossAxisSpacing: 12,
                      // Square icon plus the pill underneath.
                      childAspectRatio: 0.74,
                    ),
                    itemCount: tiles.length,
                    itemBuilder: (context, index) =>
                        _TileButton(tile: tiles[index]),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuTile {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _MenuTile({
    required this.label,
    required this.icon,
    required this.onTap,
  });
}

/// The gold ground with a faint geometric pattern, drawn rather than shipped as
/// an image so it stays sharp at every size and adds nothing to the APK.
class _HomeGround extends StatelessWidget {
  const _HomeGround();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: HomePalette.ground(context),
          stops: const [0.0, 0.45, 1.0],
        ),
      ),
      child: CustomPaint(painter: _PatternPainter(Theme.of(context).colorScheme.primary)),
    );
  }
}

class _PatternPainter extends CustomPainter {
  final Color tint;

  _PatternPainter(this.tint);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = tint.withValues(alpha: 0.07)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    // Interlocking eight-point stars on a diagonal lattice: quiet, tileable,
    // and unmistakably a pattern rather than a picture.
    const step = 64.0;
    for (double y = -step; y < size.height + step; y += step) {
      for (double x = -step; x < size.width + step; x += step) {
        final ox = ((y / step).round().isEven) ? 0.0 : step / 2;
        _star(canvas, Offset(x + ox, y), step * 0.34, paint);
      }
    }

    // A soft light down the middle, so the grid reads against the pattern.
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -0.15),
          radius: 1.1,
          colors: [Color(0x22FFFFFF), Color(0x00FFFFFF)],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );
  }

  void _star(Canvas canvas, Offset c, double r, Paint paint) {
    final path = Path();
    for (var i = 0; i < 16; i++) {
      final angle = (i * math.pi) / 8 - math.pi / 2;
      final radius = i.isEven ? r : r * 0.52;
      final p = Offset(
        c.dx + radius * math.cos(angle),
        c.dy + radius * math.sin(angle),
      );
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _PatternPainter oldDelegate) =>
      oldDelegate.tint != tint;
}

class _TileButton extends StatelessWidget {
  final _MenuTile tile;

  const _TileButton({required this.tile});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tile.label,
      child: InkWell(
        onTap: tile.onTap,
        borderRadius: BorderRadius.circular(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: HomePalette.tile(context),
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: HomePalette.ink(context), width: 2),
                ),
                child: Center(
                  child: Icon(
                    tile.icon,
                    size: 46,
                    color: HomePalette.ink(context),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            // The pill is drawn as wide as its words, but never wider than
            // the tile: a longer label shrinks instead of being clipped, so
            // every row keeps the same rhythm in either language.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: HomePalette.tile(context),
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: HomePalette.ink(context), width: 1.6),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    // One space between words, no leading or trailing space, so
                    // the pill always centres the same way.
                    tile.label.replaceAll(RegExp(r'\s+'), ' ').trim(),
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.cairo(
                      fontSize: 11,
                      height: 1.15,
                      color: HomePalette.ink(context),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
