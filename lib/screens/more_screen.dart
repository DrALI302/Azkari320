import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/app_settings.dart';
import 'fasting_screen.dart';
import 'ramadan_screen.dart';
import 'special_reminder_screen.dart';
import 'takbir_screen.dart';
import 'home_screen.dart';
import '../widgets/drawn_icons.dart';
import '../theme/app_theme.dart';

const _terracotta = Color(0xFF1B5E20);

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
      backgroundColor: context.appGround,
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
            title: 'قيام الليل',
            icon: Icon(Icons.nightlight_round, color: context.appPrimary),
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
            icon: Icon(Icons.event_available_outlined, color: context.appPrimary),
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
            icon: LanternIcon(color: context.appPrimary),
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(builder: (_) => const RamadanScreen()),
            ),
          ),
          const SizedBox(height: 12),
          _MoreRow(
            title: 'تكبيرات العيد والعشر من ذي الحجة',
            icon: MosqueIcon(color: context.appPrimary),
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(builder: (_) => const TakbirScreen()),
            ),
          ),
          const SizedBox(height: 12),
          _MoreRow(
            title: 'صيام التطوع',
            icon: Icon(Icons.no_food, color: context.appPrimary),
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
      color: context.appCard.withValues(alpha: 0.9),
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
            color: context.appInk,
          ),
        ),
        trailing: Icon(Icons.chevron_left_rounded, color: context.appPrimary),
        onTap: onTap,
      ),
    );
  }
}
