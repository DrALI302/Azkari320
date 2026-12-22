import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/app_settings.dart';
import 'fasting_screen.dart';
import 'home_screen.dart';

const _terracotta = Color(0xFFB45B3E);
const _ground = [Color(0xFFF6EEDC), Color(0xFFEFE1C4)];
const _ink = Color(0xFF7A4132);

/// المزيد: the extra sections, opened from the second banner in the settings
/// screen. Only the rows that really open something are listed; a row that
/// goes nowhere is worse than a row that is not there yet.
class MoreScreen extends StatelessWidget {
  final AppSettings settings;
  final ValueChanged<AppSettings> onSettingsChanged;

  const MoreScreen({
    super.key,
    required this.settings,
    required this.onSettingsChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _ground.first,
      appBar: AppBar(
        backgroundColor: _terracotta,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text('المزيد',
            style: GoogleFonts.cairo(fontWeight: FontWeight.w600)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          _MoreRow(
            title: 'أذكار المسلم اليومية',
            icon: Icons.wb_sunny_outlined,
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (_) => HomeScreen(
                  settings: settings,
                  onSettingsChanged: onSettingsChanged,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _MoreRow(
            title: 'صيام التطوع',
            icon: Icons.nightlight_outlined,
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(builder: (_) => const FastingScreen()),
            ),
          ),
        ],
      ),
    );
  }
}

class _MoreRow extends StatelessWidget {
  final String title;
  final IconData icon;
  final VoidCallback onTap;

  const _MoreRow({
    required this.title,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.75),
      borderRadius: BorderRadius.circular(18),
      child: ListTile(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        leading: Icon(icon, color: _ink),
        title: Text(
          title,
          style: GoogleFonts.cairo(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: _ink,
          ),
        ),
        trailing: const Icon(Icons.chevron_left_rounded, color: _ink),
        onTap: onTap,
      ),
    );
  }
}
