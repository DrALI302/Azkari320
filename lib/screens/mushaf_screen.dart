import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The Quran text is the Tanzil Uthmani text, bundled verbatim.
/// Copyright (C) 2007-2021 Tanzil Project, Creative Commons Attribution 3.0,
/// https://tanzil.net — the notice has to travel with the text, so it is shown
/// at the bottom of the index and again at the end of every surah.
class MushafScreen extends StatefulWidget {
  const MushafScreen({super.key});

  @override
  State<MushafScreen> createState() => _MushafScreenState();
}

class _MushafScreenState extends State<MushafScreen> {
  static const _lastSurahKey = 'mushaf_last_surah';
  static const _lastAyahKey = 'mushaf_last_ayah';

  List<_Surah>? _surahs;
  String? _error;
  int? _lastSurah;
  int _lastAyah = 1;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final raw = await DefaultAssetBundle.of(context)
          .loadString('assets/quran/quran_uthmani.json');
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final list = (data['surahs'] as List)
          .map((e) => _Surah.fromJson(e as Map<String, dynamic>))
          .toList();
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _surahs = list;
        _lastSurah = prefs.getInt(_lastSurahKey);
        _lastAyah = prefs.getInt(_lastAyahKey) ?? 1;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '$e');
    }
  }

  Future<void> _remember(int surah, int ayah) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_lastSurahKey, surah);
    await prefs.setInt(_lastAyahKey, ayah);
  }

  void _open(int surahNumber, {int ayah = 1}) {
    final surahs = _surahs;
    if (surahs == null) return;
    final surah = surahs.firstWhere((s) => s.number == surahNumber);
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => _SurahReader(
          surah: surah,
          startAyah: ayah,
          totalSurahs: surahs.length,
          surahAt: (n) => surahs.firstWhere((s) => s.number == n),
          onRead: _remember,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final surahs = _surahs;

    return Scaffold(
      appBar: AppBar(title: const Text('المصحف')),
      body: _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('تعذر تحميل نص المصحف\n$_error',
                    textAlign: TextAlign.center),
              ),
            )
          : surahs == null
              ? const Center(child: CircularProgressIndicator())
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
                  itemCount: surahs.length + 2,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return _ContinueCard(
                        surah: _lastSurah,
                        ayah: _lastAyah,
                        nameFor: (n) => surahs
                            .firstWhere((s) => s.number == n)
                            .name,
                        onTap: (n, a) => _open(n, ayah: a),
                      );
                    }
                    if (index == surahs.length + 1) {
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(8, 24, 8, 8),
                        child: Text(
                          'نص القرآن: مشروع تنزيل (Tanzil.net) — رخصة المشاع '
                          'الإبداعي بنسبة المصنف 3.0. النص منقول كما هو دون تغيير.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            height: 1.6,
                          ),
                        ),
                      );
                    }
                    final surah = surahs[index - 1];
                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      child: ListTile(
                        onTap: () => _open(surah.number),
                        leading: CircleAvatar(
                          backgroundColor: scheme.primaryContainer,
                          child: Text(
                            _arabicNumber(surah.number),
                            style: TextStyle(
                              color: scheme.onPrimaryContainer,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        title: Text(
                          surah.name,
                          style: GoogleFonts.amiri(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          '${_arabicNumber(surah.ayahCount)} آية'
                          ' · ${surah.revelation}',
                          style: theme.textTheme.bodySmall,
                        ),
                        trailing: const Icon(Icons.chevron_left_rounded),
                      ),
                    );
                  },
                ),
    );
  }
}

class _ContinueCard extends StatelessWidget {
  final int? surah;
  final int ayah;
  final String Function(int) nameFor;
  final void Function(int surah, int ayah) onTap;

  const _ContinueCard({
    required this.surah,
    required this.ayah,
    required this.nameFor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = surah;
    if (s == null) return const SizedBox.shrink();
    return Card(
      color: scheme.primaryContainer,
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: () => onTap(s, ayah),
        leading: Icon(Icons.bookmark_rounded, color: scheme.onPrimaryContainer),
        title: Text(
          'متابعة القراءة',
          style: TextStyle(
            color: scheme.onPrimaryContainer,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          '${nameFor(s)} · الآية ${_arabicNumber(ayah)}',
          style: TextStyle(color: scheme.onPrimaryContainer),
        ),
        trailing: Icon(Icons.chevron_left_rounded,
            color: scheme.onPrimaryContainer),
      ),
    );
  }
}

class _SurahReader extends StatefulWidget {
  final _Surah surah;
  final int startAyah;
  final int totalSurahs;
  final _Surah Function(int) surahAt;
  final Future<void> Function(int surah, int ayah) onRead;

  const _SurahReader({
    required this.surah,
    required this.startAyah,
    required this.totalSurahs,
    required this.surahAt,
    required this.onRead,
  });

  @override
  State<_SurahReader> createState() => _SurahReaderState();
}

class _SurahReaderState extends State<_SurahReader> {
  late _Surah _surah = widget.surah;
  late final ScrollController _controller = ScrollController();
  final _itemKeys = <int, GlobalKey>{};
  int _currentAyah = 1;

  @override
  void initState() {
    super.initState();
    _currentAyah = widget.startAyah.clamp(1, _surah.ayahCount);
    WidgetsBinding.instance.addPostFrameCallback((_) => _jumpTo(_currentAyah));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _jumpTo(int ayah) {
    final key = _itemKeys[ayah];
    final ctx = key?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(ctx,
          duration: const Duration(milliseconds: 250), alignment: 0.1);
    }
  }

  void _goTo(int surahNumber) {
    if (surahNumber < 1 || surahNumber > widget.totalSurahs) return;
    setState(() {
      _surah = widget.surahAt(surahNumber);
      _currentAyah = 1;
      _itemKeys.clear();
    });
    widget.onRead(_surah.number, 1);
    if (_controller.hasClients) _controller.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final ayahs = _surah.ayahs;
    final showBismillah = _surah.number != 1 && _surah.number != 9;

    return Scaffold(
      appBar: AppBar(
        title: Text(_surah.name),
        actions: [
          IconButton(
            tooltip: 'السورة السابقة',
            onPressed:
                _surah.number > 1 ? () => _goTo(_surah.number - 1) : null,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
          IconButton(
            tooltip: 'السورة التالية',
            onPressed: _surah.number < widget.totalSurahs
                ? () => _goTo(_surah.number + 1)
                : null,
            icon: const Icon(Icons.chevron_left_rounded),
          ),
        ],
      ),
      body: ListView.builder(
        controller: _controller,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        itemCount: ayahs.length + (showBismillah ? 2 : 1),
        itemBuilder: (context, index) {
          if (showBismillah && index == 0) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
                textAlign: TextAlign.center,
                style: GoogleFonts.amiri(fontSize: 24, height: 1.9),
              ),
            );
          }
          final offset = showBismillah ? 1 : 0;
          final i = index - offset;
          if (i >= ayahs.length) {
            return Padding(
              padding: const EdgeInsets.only(top: 24),
              child: Text(
                'نص القرآن: مشروع تنزيل (Tanzil.net) — رخصة المشاع الإبداعي '
                'بنسبة المصنف 3.0.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
            );
          }
          final ayah = ayahs[i];
          final key = _itemKeys.putIfAbsent(ayah.number, () => GlobalKey());
          final highlight = ayah.number == _currentAyah;
          return Container(
            key: key,
            margin: const EdgeInsets.symmetric(vertical: 3),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: highlight
                  ? scheme.primaryContainer.withValues(alpha: 0.5)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${ayah.text} ',
                    style: GoogleFonts.amiri(fontSize: 25, height: 2.0),
                  ),
                  TextSpan(
                    text: '﴿${_arabicNumber(ayah.number)}﴾',
                    style: GoogleFonts.amiri(
                      fontSize: 21,
                      color: scheme.primary,
                    ),
                  ),
                ],
              ),
              textAlign: TextAlign.right,
              textDirection: TextDirection.rtl,
            ),
          );
        },
      ),
    );
  }
}

class _Surah {
  final int number;
  final List<_Ayah> ayahs;

  const _Surah({required this.number, required this.ayahs});

  factory _Surah.fromJson(Map<String, dynamic> json) => _Surah(
        number: json['n'] as int,
        ayahs: (json['ayahs'] as List)
            .map((e) => _Ayah.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  int get ayahCount => ayahs.length;
  String get name => _surahNames[number - 1];
  String get revelation => _surahRevelation[number - 1];
}

class _Ayah {
  final int number;
  final String text;

  const _Ayah({required this.number, required this.text});

  factory _Ayah.fromJson(Map<String, dynamic> json) =>
      _Ayah(number: json['a'] as int, text: json['t'] as String);
}

const List<String> _surahRevelation = [
  'مكية', 'مدنية', 'مدنية', 'مدنية', 'مدنية', 'مكية', 'مكية', 'مدنية',
  'مدنية', 'مكية', 'مكية', 'مكية', 'مدنية', 'مكية', 'مكية', 'مكية',
  'مكية', 'مكية', 'مكية', 'مكية', 'مكية', 'مدنية', 'مكية', 'مكية',
  'مكية', 'مكية', 'مكية', 'مكية', 'مكية', 'مكية', 'مكية', 'مكية',
  'مدنية', 'مكية', 'مكية', 'مكية', 'مكية', 'مكية', 'مكية', 'مكية',
  'مكية', 'مكية', 'مكية', 'مكية', 'مكية', 'مكية', 'مدنية', 'مدنية',
  'مدنية', 'مكية', 'مكية', 'مكية', 'مكية', 'مكية', 'مكية', 'مكية',
  'مكية', 'مدنية', 'مدنية', 'مدنية', 'مدنية', 'مدنية', 'مدنية', 'مدنية',
  'مدنية', 'مدنية', 'مكية', 'مكية', 'مكية', 'مكية', 'مكية', 'مكية',
  'مكية', 'مكية', 'مكية', 'مكية', 'مكية', 'مكية', 'مكية', 'مكية',
  'مكية', 'مكية', 'مكية', 'مكية', 'مكية', 'مكية', 'مكية', 'مكية',
  'مكية', 'مكية', 'مكية', 'مكية', 'مكية', 'مكية', 'مكية', 'مكية',
  'مدنية', 'مدنية', 'مدنية', 'مدنية', 'مدنية', 'مدنية', 'مدنية', 'مدنية',
  'مكية', 'مكية', 'مكية', 'مكية', 'مكية', 'مكية', 'مكية', 'مكية',
  'مكية', 'مكية', 'مكية', 'مكية', 'مكية', 'مكية',
];

const List<String> _surahNames = [
  'الفاتحة', 'البقرة', 'آل عمران', 'النساء', 'المائدة', 'الأنعام',
  'الأعراف', 'الأنفال', 'التوبة', 'يونس', 'هود', 'يوسف', 'الرعد',
  'إبراهيم', 'الحجر', 'النحل', 'الإسراء', 'الكهف', 'مريم', 'طه',
  'الأنبياء', 'الحج', 'المؤمنون', 'النور', 'الفرقان', 'الشعراء',
  'النمل', 'القصص', 'العنكبوت', 'الروم', 'لقمان', 'السجدة', 'الأحزاب',
  'سبأ', 'فاطر', 'يس', 'الصافات', 'ص', 'الزمر', 'غافر', 'فصلت',
  'الشورى', 'الزخرف', 'الدخان', 'الجاثية', 'الأحقاف', 'محمد', 'الفتح',
  'الحجرات', 'ق', 'الذاريات', 'الطور', 'النجم', 'القمر', 'الرحمن',
  'الواقعة', 'الحديد', 'المجادلة', 'الحشر', 'الممتحنة', 'الصف',
  'الجمعة', 'المنافقون', 'التغابن', 'الطلاق', 'التحريم', 'الملك',
  'القلم', 'الحاقة', 'المعارج', 'نوح', 'الجن', 'المزمل', 'المدثر',
  'القيامة', 'الإنسان', 'المرسلات', 'النبأ', 'النازعات', 'عبس',
  'التكوير', 'الانفطار', 'المطففين', 'الانشقاق', 'البروج', 'الطارق',
  'الأعلى', 'الغاشية', 'الفجر', 'البلد', 'الشمس', 'الليل', 'الضحى',
  'الشرح', 'التين', 'العلق', 'القدر', 'البينة', 'الزلزلة', 'العاديات',
  'القارعة', 'التكاثر', 'العصر', 'الهمزة', 'الفيل', 'قريش', 'الماعون',
  'الكوثر', 'الكافرون', 'النصر', 'المسد', 'الإخلاص', 'الفلق', 'الناس',
];

String _arabicNumber(int value) {
  const western = '0123456789';
  const eastern = '٠١٢٣٤٥٦٧٨٩';
  return value
      .toString()
      .split('')
      .map((c) {
        final i = western.indexOf(c);
        return i == -1 ? c : eastern[i];
      })
      .join();
}
