import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../l10n/app_strings.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static List<String> get _privacy => [
    L.pick('يحفظ تطبيق أذكاري جميع بياناتك (الأقسام والأذكار والعدادات والإعدادات) على جهازك فقط.', "Azkari keeps all of your data (sections, azkar, counters and settings) on your device only."),
    L.pick('لا يتطلب التطبيق إنشاء حساب، ولا يجمع أي بيانات شخصية، ولا يستخدم الإعلانات أو أدوات التتبع.', "The app needs no account, collects no personal data, and uses no ads or tracking."),
    L.pick('مواقيت الصلاة تُحسب داخل الجهاز من المدينة أو الإحداثيات التي تختارها، أو من موقعك الحالي (GPS) لو سمحت به، ولا يُرسل موقعك لأي جهة.', "Prayer times are calculated on the device from the city or coordinates you choose, or from your current location (GPS) if you allow it, and your location is never sent anywhere."),
    L.pick('الإشعارات (تذكير الصباح والمساء) محلية بالكامل ويمكن إيقافها في أي وقت من الإعدادات.', "The notifications (the morning and evening reminders) are entirely local and can be switched off at any time from the settings."),
    L.pick('النسخة الاحتياطية ملف JSON تنشئه أنت وتحتفظ به أو تشاركه بنفسك، ولا يتم رفعه تلقائياً إلى أي خادم.', "The backup is a JSON file you create and keep or share yourself; it is never uploaded to any server automatically."),
    L.pick('يمكنك حذف جميع بياناتك في أي وقت بحذف التطبيق من جهازك.', "You can delete all of your data at any time by deleting the app from your device."),
  ];

  static List<String> get _licences => [
    L.pick('نص القرآن: مشروع تنزيل (Tanzil.net)، رخصة المشاع الإبداعي بنسبة المصنف 3.0، ', "Quran text: the Tanzil project (Tanzil.net), Creative Commons Attribution 3.0, ") +
        L.pick('منقول كما هو دون تغيير.', "reproduced unchanged."),
    L.pick('التفسير الميسر: مجمع الملك فهد لطباعة المصحف الشريف، عبر مجموعة ', "The Muyassar tafsir: the King Fahd Complex for the Printing of the Holy Quran, via the open-source ") +
        L.pick('tafsir_api المفتوحة المصدر، مضمّن للقراءة بدون إنترنت.', "tafsir_api collection, bundled for reading offline."),
    L.pick('تسجيل الأذان ١: Beautiful adhan.ogg للمؤلف Adam-synagda، رخصة CC0 1.0 ', "Adhan recording 1: Beautiful adhan.ogg by Adam-synagda, CC0 1.0 ") +
        L.pick('(ملكية عامة) — Wikimedia Commons.', "(public domain) — Wikimedia Commons."),
    L.pick('تسجيل الأذان ٢: Azan.ogg للمؤلف Andrewler، رخصة CC BY-SA 4.0، ', "Adhan recording 2: Azan.ogg by Andrewler, CC BY-SA 4.0, ") +
        L.pick('مستخدم دون تعديل — Wikimedia Commons.', "used unmodified — Wikimedia Commons."),
  ];

  static const String privacyPolicyUrl =
      'https://drali302.github.io/Azkari320/privacy.html';

  static Future<void> _openPrivacyPolicy() async {
    final uri = Uri.parse(privacyPolicyUrl);
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // No browser available; the same text is on this screen anyway.
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(L.pick('عن التطبيق', "About the app"))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: scheme.primary,
                borderRadius: BorderRadius.circular(28),
              ),
              child: Icon(Icons.mosque_rounded,
                  size: 56, color: scheme.onPrimary),
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: Text(L.pick('أذكاري', "Azkari"),
                style: GoogleFonts.amiri(
                    fontSize: 32, fontWeight: FontWeight.bold)),
          ),
          Center(
            child: FutureBuilder<PackageInfo>(
              future: PackageInfo.fromPlatform(),
              builder: (context, snapshot) {
                final info = snapshot.data;
                final label = info == null
                    ? L.pick('الإصدار 1.0.0', "Version 1.0.0")
                    : L.pick('الإصدار ${info.version} (${info.buildNumber})', "Version ${info.version} (${info.buildNumber})");
                return Text(
                  label,
                  style: GoogleFonts.cairo(
                      fontSize: 13,
                      color: scheme.onSurface.withValues(alpha: 0.6)),
                );
              },
            ),
          ),
          Center(
            child: TextButton.icon(
              onPressed: _openPrivacyPolicy,
              icon: const Icon(Icons.privacy_tip_outlined, size: 18),
              label: Text(L.pick('سياسة الخصوصية على الويب', "The privacy policy on the web")),
            ),
          ),
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                L.pick('تطبيق لأذكار الصباح والمساء وغيرها، مع عدادات للتكرار، ', "An app for the morning and evening azkar and more, with repeat counters, ") +
        L.pick('ومفضلة، وإحصائيات، وتسبيح وصلاة على النبي، ومواقيت الصلاة ', "favourites, statistics, tasbeeh and salawat, prayer times ") +
        L.pick('والتاريخ الهجري، ونسخ احتياطي واستعادة. كل الأقسام والأذكار ', "and the hijri date, plus backup and restore. Every section and entry ") +
        L.pick('قابلة للتعديل والترتيب كما تحب.', "can be edited and reordered however you like."),
                style: GoogleFonts.cairo(fontSize: 14, height: 1.8),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.privacy_tip_outlined, color: scheme.primary),
                      const SizedBox(width: 10),
                      Text(L.pick('سياسة الخصوصية', "Privacy policy"),
                          style: GoogleFonts.cairo(
                              fontSize: 17, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  for (final line in _privacy)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 8, left: 10),
                            child: Icon(Icons.circle,
                                size: 6, color: scheme.primary),
                          ),
                          Expanded(
                            child: Text(line,
                                style: GoogleFonts.cairo(
                                    fontSize: 13.5, height: 1.7)),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.audio_file_rounded, color: scheme.primary),
                      const SizedBox(width: 10),
                      Text(L.pick('المصادر والتراخيص', "Sources and licences"),
                          style: GoogleFonts.cairo(
                              fontSize: 17, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  for (final line in _licences)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 8, left: 10),
                            child: Icon(Icons.circle,
                                size: 6, color: scheme.primary),
                          ),
                          Expanded(
                            child: Text(line,
                                style: GoogleFonts.cairo(
                                    fontSize: 13, height: 1.7)),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
