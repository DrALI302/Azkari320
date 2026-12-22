import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_theme.dart';
import '../l10n/app_strings.dart';


/// تكبيرات العيد والعشر من ذي الحجة: the takbir as it is reported from Ibn
/// Mas'ud, with the citation under it, and a counter to keep count while he
/// says it. Text page only — there is no recording here, and none is invented.
class TakbirScreen extends StatefulWidget {
  const TakbirScreen({super.key});

  @override
  State<TakbirScreen> createState() => _TakbirScreenState();
}

class _TakbirScreenState extends State<TakbirScreen> {
  int _count = 0;

  static const _takbir =
      'اللهُ أكبرُ، اللهُ أكبرُ، لا إلهَ إلا اللهُ، واللهُ أكبرُ، اللهُ أكبرُ، '
      'وللهِ الحمدُ';

  static final _source =
      L.pick('أثر عبد الله بن مسعود رضي الله عنه: كان يكبّر أيام التشريق بهذا اللفظ. ', "Reported from Abdullah ibn Masud, may Allah be pleased with him: he would say the takbir on the days of Tashriq in these words. ") +
      L.pick('إسناده صحيح — الألباني، إرواء الغليل 3/125.', "Its chain is sound — al-Albani, Irwa al-Ghalil 3/125.");

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          L.pick('تكبيرات العيد والعشر', "Takbir of the Eid and the ten days"),
          style: GoogleFonts.cairo(fontWeight: FontWeight.w600, fontSize: 17),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _takbir,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.amiri(fontSize: 26, height: 2.0),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _source,
                    textAlign: TextAlign.right,
                    style: GoogleFonts.cairo(
                      fontSize: 11.5,
                      height: 1.6,
                      color: context.appPrimary.withValues(alpha: 0.85),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              child: Column(
                children: [
                  Text(
                    '$_count',
                    style: GoogleFonts.cairo(
                      fontSize: 44,
                      fontWeight: FontWeight.w700,
                      color: context.appPrimary,
                    ),
                  ),
                  Text(
                    L.pick('مرة', "times"),
                    style: GoogleFonts.cairo(fontSize: 12, color: context.appPrimary),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FilledButton.icon(
                        onPressed: () => setState(() => _count++),
                        icon: const Icon(Icons.add, size: 18),
                        label: Text(L.pick('كبّر', "Say the takbir"),
                            style: GoogleFonts.cairo(fontSize: 14)),
                      ),
                      const SizedBox(width: 12),
                      OutlinedButton(
                        onPressed: _count == 0
                            ? null
                            : () => setState(() => _count = 0),
                        child: Text(L.pick('تصفير', "Reset"),
                            style: GoogleFonts.cairo(fontSize: 14)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                L.pick('الصفحة دي نص بس — مفيش صوت. لو بعت تسجيل تكبيرات، هنضيفه ', "This page is text only — there is no audio. If you send a takbir recording, it goes ") +
                L.pick('للبيلد الشخصي زي ما عملنا مع تسجيلات الأذان.', "into the personal build the way the adhan recordings did."),
                style: GoogleFonts.cairo(
                    fontSize: 11.5, height: 1.6, color: context.appPrimary),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
