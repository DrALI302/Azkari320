import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const _privacy = [
    'يحفظ تطبيق أذكاري جميع بياناتك (الأقسام والأذكار والعدادات والإعدادات) على جهازك فقط.',
    'لا يتطلب التطبيق إنشاء حساب، ولا يجمع أي بيانات شخصية، ولا يستخدم الإعلانات أو أدوات التتبع.',
    'مواقيت الصلاة تُحسب داخل الجهاز من المدينة أو الإحداثيات التي تختارها، أو من موقعك الحالي (GPS) لو سمحت به، ولا يُرسل موقعك لأي جهة.',
    'الإشعارات (تذكير الصباح والمساء) محلية بالكامل ويمكن إيقافها في أي وقت من الإعدادات.',
    'النسخة الاحتياطية ملف JSON تنشئه أنت وتحتفظ به أو تشاركه بنفسك، ولا يتم رفعه تلقائياً إلى أي خادم.',
    'يمكنك حذف جميع بياناتك في أي وقت بحذف التطبيق من جهازك.',
  ];

  static const _licences = [
    'نص القرآن: مشروع تنزيل (Tanzil.net)، رخصة المشاع الإبداعي بنسبة المصنف 3.0، '
        'منقول كما هو دون تغيير.',
    'التفسير الميسر: مجمع الملك فهد لطباعة المصحف الشريف، عبر مجموعة '
        'tafsir_api المفتوحة المصدر، مضمّن للقراءة بدون إنترنت.',
    'تسجيل الأذان ١: Beautiful adhan.ogg للمؤلف Adam-synagda، رخصة CC0 1.0 '
        '(ملكية عامة) — Wikimedia Commons.',
    'تسجيل الأذان ٢: Azan.ogg للمؤلف Andrewler، رخصة CC BY-SA 4.0، '
        'مستخدم دون تعديل — Wikimedia Commons.',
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
      appBar: AppBar(title: const Text('عن التطبيق')),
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
            child: Text('أذكاري',
                style: GoogleFonts.amiri(
                    fontSize: 32, fontWeight: FontWeight.bold)),
          ),
          Center(
            child: FutureBuilder<PackageInfo>(
              future: PackageInfo.fromPlatform(),
              builder: (context, snapshot) {
                final info = snapshot.data;
                final label = info == null
                    ? 'الإصدار 1.0.0'
                    : 'الإصدار ${info.version} (${info.buildNumber})';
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
              label: const Text('سياسة الخصوصية على الويب'),
            ),
          ),
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'تطبيق لأذكار الصباح والمساء وغيرها، مع عدادات للتكرار، '
                'ومفضلة، وإحصائيات، وتسبيح وصلاة على النبي، ومواقيت الصلاة '
                'والتاريخ الهجري، ونسخ احتياطي واستعادة. كل الأقسام والأذكار '
                'قابلة للتعديل والترتيب كما تحب.',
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
                      Text('سياسة الخصوصية',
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
                      Text('المصادر والتراخيص',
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
