import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/app_settings.dart';
import 'home_screen.dart';
import 'mushaf_screen.dart';
import 'qibla_screen.dart';
import 'tasbeeh_hub_screen.dart';
import 'prayer_dashboard_screen.dart';
import 'salawat_screen.dart';
import 'settings_screen.dart';

/// The home menu: a grid of labelled tiles, one per thing the app really does.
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
        text: 'تطبيق أذكاري — أذكار الصباح والمساء والنوم، مواقيت الصلاة، '
            'المصحف، والعدادات.\n'
            'https://play.google.com/store/apps/details?id=$_packageId',
      ),
    );
  }

  Future<void> _rateApp() async {
    final market = Uri.parse('market://details?id=$_packageId');
    final web =
        Uri.parse('https://play.google.com/store/apps/details?id=$_packageId');
    try {
      if (await launchUrl(market, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // No Play Store app: fall through to the web page.
    }
    try {
      await launchUrl(web, mode: LaunchMode.externalApplication);
    } catch (_) {
      // Nothing opened.
    }
  }

  void _push(BuildContext context, Widget page) {
    Navigator.push<void>(context, MaterialPageRoute(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final tiles = <_MenuTile>[
      _MenuTile(
        label: 'مواقيت الصلاة',
        icon: Icons.access_time_filled_rounded,
        onTap: () => _push(
          context,
          PrayerDashboardScreen(
            continueLabel: 'رجوع',
            onContinue: () => Navigator.pop(context),
          ),
        ),
      ),
      _MenuTile(
        label: 'الأذكار',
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
        label: 'اتجاه القبلة',
        icon: Icons.explore_rounded,
        onTap: () => _push(context, const QiblaScreen()),
      ),
      _MenuTile(
        label: 'المصحف',
        icon: Icons.auto_stories_rounded,
        onTap: () => _push(context, const MushafScreen()),
      ),
      _MenuTile(
        label: 'التسبيح',
        icon: Icons.radio_button_checked_rounded,
        onTap: () => _push(context, const TasbeehHubScreen()),
      ),
      _MenuTile(
        label: 'الصلاة على النبي',
        icon: Icons.favorite_rounded,
        onTap: () => _push(context, const SalawatScreen()),
      ),
      _MenuTile(
        label: 'مشاركة التطبيق',
        icon: Icons.share_rounded,
        onTap: _shareApp,
      ),
      _MenuTile(
        label: 'تقييم التطبيق',
        icon: Icons.star_rounded,
        onTap: _rateApp,
      ),
      _MenuTile(
        label: 'الإعدادات',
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
      appBar: AppBar(title: const Text('أذكاري')),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth > 600 ? 4 : 3;
            return GridView.count(
              padding: const EdgeInsets.all(16),
              crossAxisCount: columns,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              childAspectRatio: 0.82,
              children: [
                for (final tile in tiles)
                  _TileButton(tile: tile, scheme: scheme),
              ],
            );
          },
        ),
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

class _TileButton extends StatelessWidget {
  final _MenuTile tile;
  final ColorScheme scheme;

  const _TileButton({required this.tile, required this.scheme});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: scheme.primaryContainer.withValues(alpha: 0.35),
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: tile.onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(tile.icon, size: 30, color: scheme.primary),
              ),
              const SizedBox(height: 8),
              Text(
                tile.label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.cairo(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
