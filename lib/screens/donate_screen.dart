import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_strings.dart';
import '../theme/app_theme.dart';


/// تبرع: the tile that took the duplicate prayer-times slot. It only opens
/// pages in the browser; the app itself never takes money, and nothing here
/// asks for a card, a number or a login.
///
/// Each organisation below was checked at its own donation page before it was
/// written down, and the link is the page that page itself calls its donation
/// page. A link that stops working is a link to remove, not to guess again.
class DonateScreen extends StatelessWidget {
  final VoidCallback onShare;
  final VoidCallback onRate;

  const DonateScreen({
    super.key,
    required this.onShare,
    required this.onRate,
  });

  static List<({String name, String note, String url})> get _charities => <({String name, String note, String url})>[
    (
      name: L.pick('مؤسسة مصر الخير', "Misr El Kheir Foundation"),
      note: L.pick('أوجه تبرع متعددة: طعام، صحة، تعليم، وسكن', "Many ways to give: food, health, education and housing"),
      url: 'https://mekeg.org/ar/donations/products',
    ),
    (
      name: L.pick('بنك الطعام المصري', "Egyptian Food Bank"),
      note: L.pick('تأمين الغذاء ومكافحة الجوع', "Securing food and fighting hunger"),
      url: 'https://www.efb.eg/ar/donate-now',
    ),
    (
      name: L.pick('جمعية رسالة', "Resala"),
      note: L.pick('تبرع أونلاين وكفالة أسر', "Give online and sponsor families"),
      url: 'https://resala.org/donations/',
    ),
    (
      name: L.pick('الهلال الأحمر المصري', "Egyptian Red Crescent"),
      note: L.pick('الإغاثة والرعاية الصحية', "Relief and health care"),
      url: 'https://www.egyptianrc.org/ar/donation',
    ),
  ];

  Future<void> _open(BuildContext context, String url) async {
    final ok = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(L.pick('مقدرتش أفتح الرابط، جرّب تاني', "Could not open the link, try again"))),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.appGround,
      appBar: AppBar(
        title: Text(L.t('donate.title')),
        backgroundColor: context.appPrimary,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
        children: [
          Text(
            L.t('donate.charities'),
            style: GoogleFonts.cairo(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: context.appPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            L.t('donate.explain'),
            style: GoogleFonts.cairo(fontSize: 12.5, color: context.appInkSoft),
          ),
          const SizedBox(height: 10),
          for (final c in _charities) ...[
            _DonateRow(
              title: c.name,
              note: c.note,
              icon: Icons.volunteer_activism_rounded,
              onTap: () => _open(context, c.url),
            ),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 10),
          Text(
            L.t('donate.support'),
            style: GoogleFonts.cairo(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: context.appPrimary,
            ),
          ),
          const SizedBox(height: 10),
          _DonateRow(
            title: L.t('donate.share'),
            note: L.pick('أسهل دعم: وصّله لحد ممكن يستفيد بيه', "The easiest support: pass it on to someone who can use it"),
            icon: Icons.share_rounded,
            onTap: onShare,
          ),
          const SizedBox(height: 10),
          _DonateRow(
            title: L.t('donate.rate'),
            note: L.pick('تقييمك بيساعد غيرك يلاقيه', "Your rating helps others find it"),
            icon: Icons.star_rounded,
            onTap: onRate,
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: context.appCard.withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.appPrimary.withValues(alpha: 0.18)),
            ),
            child: Text(
              L.pick('التطبيق مجاني وبلا إعلانات، ومش بيطلب منك فلوس في أي شاشة. ', "The app is free with no ads, and it never asks you for money on any screen. ") +
              L.pick('اللي بيدعمه بجد إنك تستخدمه وتشاركه وتدعي.', "What really supports it is that you use it, share it and make dua."),
              style: GoogleFonts.cairo(
                fontSize: 12.5,
                height: 1.7,
                color: context.appInk,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DonateRow extends StatelessWidget {
  final String title;
  final String note;
  final IconData icon;
  final VoidCallback onTap;

  const _DonateRow({
    required this.title,
    required this.note,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.appCard.withValues(alpha: 0.9),
      borderRadius: BorderRadius.circular(18),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        leading: Icon(icon, color: context.appPrimary),
        title: Text(
          title,
          style: GoogleFonts.cairo(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: context.appPrimary,
          ),
        ),
        subtitle: Text(
          note,
          style: GoogleFonts.cairo(fontSize: 12, color: context.appInkSoft),
        ),
        trailing: Icon(Icons.chevron_left_rounded, color: context.appPrimary),
        onTap: onTap,
      ),
    );
  }
}
