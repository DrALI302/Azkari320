import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_strings.dart';
import '../models/app_settings.dart';
import '../models/section.dart';
import '../services/day_context.dart';
import '../services/prayer_service.dart';
import '../services/storage_service.dart';
import '../services/wird_service.dart';
import '../theme/app_theme.dart';
import '../widgets/drawn_icons.dart';
import 'home_screen.dart';
import 'khatma_screen.dart';
import 'mushaf_screen.dart';
import 'prayer_azkar_screen.dart';
import 'qibla_screen.dart';
import 'search_screen.dart';
import 'situational_screen.dart';
import 'tasbeeh_hub_screen.dart';
import 'tasbeeh_screen.dart';
import 'prayer_dashboard_screen.dart';
import 'azkar_screen.dart';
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

/// The home menu: where he stands in his day, then a grid of labelled tiles,
/// one per thing the app really does, in the order he arranged them.
class MenuScreen extends StatefulWidget {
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

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> with WidgetsBindingObserver {
  final _storage = StorageService.instance;
  final _wird = WirdService.instance;

  List<Section> _sections = const [];
  DayMomentInfo _moment = const DayMomentInfo(
    moment: DayMoment.idle,
    sectionNeedle: '',
    postPrayer: false,
    title: '',
    subtitle: '',
    action: '',
    icon: Icons.circle_outlined,
  );
  String _status = '';
  int _streak = 0;
  List<bool> _week = const [];
  DateTime? _missed;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final settings = await PrayerService.instance.load();
    final sections = await _storage.loadSections();
    await _wird.refresh(sections);
    final status = await _wird.statusLine(sections);
    final streak = await _wird.streak();
    final week = await _wird.lastSeven();
    final missed = await _wird.missedDay();
    if (!mounted) return;
    setState(() {
      _sections = sections;
      _moment = DayContext.now(settings);
      _status = status;
      _streak = streak;
      _week = week;
      _missed = missed;
    });
  }

  Section? _sectionFor(String needle) {
    for (final section in _sections) {
      if (section.name.contains(needle)) return section;
    }
    return null;
  }

  void _openMoment() {
    if (_moment.postPrayer) {
      _push(context, const PrayerAzkarScreen());
      return;
    }
    final section = _sectionFor(_moment.sectionNeedle);
    if (section == null) return;
    _push(
      context,
      AzkarScreen(sectionId: section.id, settings: widget.settings),
    );
  }

  Future<void> _catchUp() async {
    final day = _missed;
    if (day == null) return;
    await _wird.catchUp(day);
    await _load();
  }

  Future<void> _shareApp() async {
    await SharePlus.instance.share(
      ShareParams(
        text: '${L.pick('تطبيق أذكاري — أذكار الصباح والمساء والنوم، مواقيت الصلاة، المصحف، والعدادات.', 'Azkari — the morning, evening and sleep azkar, prayer times, the mushaf and the counters.')}\n'
            'https://play.google.com/store/apps/details?id=${MenuScreen._packageId}',
      ),
    );
  }

  /// The rating link has to work on whatever store installed the app. Play is
  /// tried first because it is the one that answers `market://`; on a phone
  /// without Play (an AppGallery install) both fail, and the app then says so
  /// in plain words instead of leaving a dead button.
  Future<void> _rateApp(BuildContext context) async {
    final market = Uri.parse('market://details?id=${MenuScreen._packageId}');
    final web = Uri.parse(
        'https://play.google.com/store/apps/details?id=${MenuScreen._packageId}');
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
        custom: (c) => MosqueIcon(color: c, size: 46),
        onTap: () => _push(
          context,
          PrayerDashboardScreen(
            continueLabel: L.pick('رجوع', "Back"),
            onContinue: () => Navigator.pop(context),
          ),
        ),
      ),
      _MenuTile(
        label: L.t('home.digitalTasbeeh'),
        icon: Icons.touch_app_rounded,
        onTap: () => _push(context, const TasbeehScreen()),
      ),
      _MenuTile(
        label: L.pick('الختمة', 'Khatma'),
        icon: Icons.auto_stories_rounded,
        onTap: () => _push(context, const KhatmaScreen()),
      ),
      _MenuTile(
        label: L.pick('أذكار المواقف', 'For the moment'),
        custom: (c) => LanternIcon(color: c, size: 46),
        onTap: () => _push(context, const SituationalScreen()),
      ),
      _MenuTile(
        label: L.pick('بحث', 'Search'),
        icon: Icons.search_rounded,
        onTap: () => _push(context, SearchScreen(settings: widget.settings)),
      ),
      _MenuTile(
        label: L.t('home.qibla'),
        custom: (c) => KaabaIcon(color: c, size: 46),
        onTap: () => _push(context, const QiblaScreen()),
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
            settings: widget.settings,
            onSettingsChanged: widget.onSettingsChanged,
          ),
        ),
      ),
      _MenuTile(
        label: L.t('home.salawat'),
        icon: Icons.volunteer_activism_rounded,
        onTap: () => _push(context, const SalawatScreen()),
      ),
      _MenuTile(
        label: L.t('home.prayerAzkar'),
        icon: Icons.nights_stay_rounded,
        onTap: () => _push(context, const PrayerAzkarScreen()),
      ),
      _MenuTile(
        label: L.t('home.tasbeeh'),
        custom: (c) => PrayerBeadsIcon(color: c, size: 46),
        onTap: () => _push(context, const TasbeehHubScreen()),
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
        label: L.t('home.share'),
        icon: Icons.share_rounded,
        onTap: _shareApp,
      ),
      _MenuTile(
        label: L.t('home.rate'),
        icon: Icons.star_rounded,
        onTap: () => _rateApp(context),
      ),
      _MenuTile(
        label: L.t('home.settings'),
        icon: Icons.settings_rounded,
        onTap: () => _push(
          context,
          SettingsScreen(
            settings: widget.settings,
            onSettingsChanged: widget.onSettingsChanged,
          ),
        ),
      ),
    ];

    return PopScope(
      canPop: widget.onBack == null,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        widget.onBack?.call();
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
                  return CustomScrollView(
                    slivers: [
                      if (_status.isNotEmpty || _week.isNotEmpty)
                        SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                        sliver: SliverToBoxAdapter(
                          child: _DayCard(
                            status: _status,
                            moment: _moment,
                            streak: _streak,
                            week: _week,
                            missed: _missed,
                            onStart: _openMoment,
                            onCatchUp: _catchUp,
                          ),
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
                        sliver: SliverGrid(
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: columns,
                            mainAxisSpacing: 18,
                            crossAxisSpacing: 12,
                            childAspectRatio: 0.74,
                          ),
                          delegate: SliverChildBuilderDelegate(
                            (context, index) =>
                                _TileButton(tile: tiles[index]),
                            childCount: tiles.length,
                          ),
                        ),
                      ),
                    ],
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

/// The line at the top of the app: where he stands today, what belongs to this
/// hour, and his streak. Nothing else competes with it.
class _DayCard extends StatelessWidget {
  final String status;
  final DayMomentInfo moment;
  final int streak;
  final List<bool> week;
  final DateTime? missed;
  final VoidCallback onStart;
  final VoidCallback onCatchUp;

  const _DayCard({
    required this.status,
    required this.moment,
    required this.streak,
    required this.week,
    required this.missed,
    required this.onStart,
    required this.onCatchUp,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = HomePalette.ink(context);
    final hasMoment = moment.moment != DayMoment.idle;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: HomePalette.tile(context),
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: ink.withValues(alpha: 0.35), width: 1.4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            status,
            style: GoogleFonts.cairo(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: ink,
              height: 1.5,
            ),
          ),
          if (hasMoment) ...[
            const SizedBox(height: 10),
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onStart,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: ink.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Icon(moment.icon, color: ink, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            moment.title,
                            style: GoogleFonts.cairo(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: ink,
                            ),
                          ),
                          Text(
                            moment.subtitle,
                            style: GoogleFonts.cairo(
                              fontSize: 11,
                              color: theme.hintColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: ink,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        moment.action,
                        style: GoogleFonts.cairo(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (week.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                // The words take the room they need; the seven days and the
                // catch-up button keep a fixed width beside them.
                Expanded(
                  child: Text(
                    streak > 0
                        ? L.pick('$streak يوم ورا بعض', '$streak days in a row')
                        : L.pick('ابدأ الورد النهاردة', 'Start today'),
                    maxLines: 2,
                    style: GoogleFonts.cairo(fontSize: 12, color: ink),
                  ),
                ),
                const SizedBox(width: 8),
                ...week.asMap().entries.map((entry) {
                  final done = entry.value;
                  return Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: done ? ink : ink.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: ink.withValues(alpha: 0.35)),
                      ),
                    ),
                  );
                }),
                if (missed != null)
                  TextButton(
                    onPressed: onCatchUp,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 28),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      L.pick('الحقها', 'Catch up'),
                      style: GoogleFonts.cairo(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: ink,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _MenuTile {
  final String label;

  /// A Material icon, or [custom] for one of the drawn ones. The drawn set
  /// exists because a few Material glyphs read as something else entirely:
  /// the meditating figure looked like a masonic mark, and a compass needle at
  /// tile size looked like a star in a circle.
  final IconData? icon;
  final Widget Function(Color)? custom;
  final VoidCallback onTap;

  const _MenuTile({
    required this.label,
    this.icon,
    this.custom,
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
      child: CustomPaint(
        painter: _PatternPainter(Theme.of(context).colorScheme.primary),
      ),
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
                  child: tile.custom?.call(HomePalette.ink(context)) ??
                      Icon(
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
