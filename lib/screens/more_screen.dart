import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/app_settings.dart';
import 'fasting_screen.dart';
import 'ramadan_screen.dart';
import 'special_reminder_screen.dart';
import 'takbir_screen.dart';
import 'home_screen.dart';
import '../widgets/drawn_icons.dart';

const _terracotta = Color(0xFF1B5E20);
const _ground = [Color(0xFFF1F8F1), Color(0xFFE3F0E3)];
const _ink = Color(0xFF1B5E20);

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
            icon: const Icon(Icons.wb_sunny_outlined, color: _ink),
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
            title: 'قيام الليل',
            icon: const Icon(Icons.nightlight_round, color: _ink),
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (_) => const SpecialReminderScreen(
                  title: 'قيام الليل',
                  subtitle: 'تذكير بالوتر وقيام الليل، مع أذكار الوتر بنصها ومصدرها',
                  body: 'قم إلى الوتر — لا تنسَ وترك الليلة',
                  notificationId: 1201,
                  channelId: 'azkari_qiyam_v1',
                  channelName: 'قيام الليل',
                  defaultTime: TimeOfDay(hour: 22, minute: 0),
                  azkarCategoryIds: ['qunut', 'witr_after'],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _MoreRow(
            title: 'إعدادات يوم الجمعة',
            icon: const Icon(Icons.event_available_outlined, color: _ink),
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (_) => const SpecialReminderScreen(
                  title: 'إعدادات يوم الجمعة',
                  subtitle: 'تذكير بقراءة سورة الكهف والصلاة على النبي ﷺ',
                  body: 'يوم الجمعة — اقرأ سورة الكهف وصلّ على النبي ﷺ',
                  notificationId: 1202,
                  channelId: 'azkari_friday_v1',
                  channelName: 'تذكير يوم الجمعة',
                  defaultTime: TimeOfDay(hour: 9, minute: 0),
                  azkarCategoryIds: ['salawat_after'],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _MoreRow(
            title: 'إعدادات رمضان',
            icon: LanternIcon(color: _ink),
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(builder: (_) => const RamadanScreen()),
            ),
          ),
          const SizedBox(height: 12),
          _MoreRow(
            title: 'تكبيرات العيد والعشر من ذي الحجة',
            icon: MosqueIcon(color: _ink),
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(builder: (_) => const TakbirScreen()),
            ),
          ),
          const SizedBox(height: 12),
          _MoreRow(
            title: 'صيام التطوع',
            icon: const Icon(Icons.no_food, color: _ink),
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
  final Widget icon;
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
        leading: icon,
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
