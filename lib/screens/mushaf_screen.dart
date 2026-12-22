import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../l10n/app_strings.dart';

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
  bool _searching = false;
  String _query = '';
  List<_Hit> _hits = const [];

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

  void _runSearch(String raw) {
    final surahs = _surahs;
    if (surahs == null) return;
    final q = _normalise(raw);
    if (q.isEmpty) {
      setState(() {
        _query = '';
        _hits = const [];
      });
      return;
    }
    final hits = <_Hit>[];
    for (final surah in surahs) {
      for (final ayah in surah.ayahs) {
        if (_normalise(ayah.text).contains(q)) {
          hits.add(_Hit(surah: surah, ayah: ayah));
          if (hits.length >= 300) break;
        }
      }
      if (hits.length >= 300) break;
    }
    setState(() {
      _query = raw;
      _hits = hits;
    });
  }

  /// Folds the Uthmani text down to what a plain keyboard can type: no
  /// diacritics, no tatweel, alef forms to bare alef, alef-maqsura to ya, and
  /// ta-marbuta to ha, so «الصلوة» and «الصلاة» find each other.
  static String _normalise(String input) {
    final buffer = StringBuffer();
    for (final rune in input.runes) {
      // Diacritics, Quranic annotation marks and tatweel.
      if ((rune >= 0x064B && rune <= 0x065F) ||
          rune == 0x0670 ||
          (rune >= 0x06D6 && rune <= 0x06ED) ||
          rune == 0x0640 ||
          rune == 0x06E1 ||
          rune == 0x06E2 ||
          rune == 0x06E5 ||
          rune == 0x06E6 ||
          rune == 0x06E7 ||
          rune == 0x06E8 ||
          rune == 0x0653 ||
          rune == 0x0654 ||
          rune == 0x0655) {
        continue;
      }
      var char = rune;
      if (char == 0x0623 || char == 0x0625 || char == 0x0622 || char == 0x0671) {
        char = 0x0627; // alef
      } else if (char == 0x0649) {
        char = 0x064A; // alef maqsura -> ya
      } else if (char == 0x0629) {
        char = 0x0647; // ta marbuta -> ha
      } else if (char == 0x0624) {
        char = 0x0648; // waw with hamza
      } else if (char == 0x0626) {
        char = 0x064A; // ya with hamza
      }
      buffer.writeCharCode(char);
    }
    return buffer.toString().trim();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final surahs = _surahs;

    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? TextField(
                autofocus: true,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: L.pick('ابحث في القرآن', "Search the Quran"),
                  border: InputBorder.none,
                ),
                onChanged: _runSearch,
              )
            : Text(L.pick('المصحف', "Mushaf")),
        actions: [
          IconButton(
            tooltip: _searching ? L.pick('إغلاق البحث', "Close search") : L.pick('بحث', "Search"),
            icon: Icon(_searching ? Icons.close_rounded : Icons.search_rounded),
            onPressed: () {
              setState(() {
                _searching = !_searching;
                if (!_searching) {
                  _query = '';
                  _hits = const [];
                }
              });
            },
          ),
        ],
      ),
      body: _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(L.pick('تعذر تحميل نص المصحف\n$_error', "Could not load the Quran text\n$_error"),
                    textAlign: TextAlign.center),
              ),
            )
          : surahs == null
              ? const Center(child: CircularProgressIndicator())
              : _query.isNotEmpty
                  ? _buildHits(context, theme, scheme)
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
                          L.pick('نص القرآن: مشروع تنزيل (Tanzil.net) — رخصة المشاع ', "Quran text: the Tanzil project (Tanzil.net) — Creative Commons ") +
                          L.pick('الإبداعي بنسبة المصنف 3.0. النص منقول كما هو دون تغيير.', "Attribution 3.0. The text is reproduced unchanged."),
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
                          '${L.pick('${_arabicNumber(surah.ayahCount)} آية', "${_arabicNumber(surah.ayahCount)} verses")}'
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

  Widget _buildHits(BuildContext context, ThemeData theme, ColorScheme scheme) {
    if (_hits.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            L.pick('مفيش نتائج لـ «$_query».\nجرّب كلمة واحدة من غير تشكيل.', "No results for \"$_query\".\nTry a single word without the vowel marks."),
            textAlign: TextAlign.center,
            style: GoogleFonts.cairo(fontSize: 14),
          ),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      itemCount: _hits.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 6, 10),
            child: Text(
              L.pick('${_arabicNumber(_hits.length)} نتيجة', "${_arabicNumber(_hits.length)} results"),
              style: GoogleFonts.cairo(
                fontSize: 12.5,
                color: scheme.onSurfaceVariant,
              ),
            ),
          );
        }
        final hit = _hits[index - 1];
        return Card(
          margin: const EdgeInsets.only(bottom: 6),
          child: ListTile(
            onTap: () => _open(hit.surah.number, ayah: hit.ayah.number),
            title: Text(
              hit.ayah.text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.amiri(fontSize: 19, height: 1.9),
            ),
            subtitle: Text(
              L.pick('${hit.surah.name} · الآية ${_arabicNumber(hit.ayah.number)}', "${hit.surah.name} · verse ${_arabicNumber(hit.ayah.number)}"),
              style: GoogleFonts.cairo(fontSize: 12),
            ),
          ),
        );
      },
    );
  }
}

class _Hit {
  final _Surah surah;
  final _Ayah ayah;

  const _Hit({required this.surah, required this.ayah});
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
          L.pick('متابعة القراءة', "Continue reading"),
          style: TextStyle(
            color: scheme.onPrimaryContainer,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          L.pick('${nameFor(s)} · الآية ${_arabicNumber(ayah)}', "${nameFor(s)} · verse ${_arabicNumber(ayah)}"),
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
  Map<int, String>? _tafsir;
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
            tooltip: L.pick('السورة السابقة', "Previous surah"),
            onPressed:
                _surah.number > 1 ? () => _goTo(_surah.number - 1) : null,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
          IconButton(
            tooltip: L.pick('السورة التالية', "Next surah"),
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
                L.pick('نص القرآن: مشروع تنزيل (Tanzil.net) — رخصة المشاع الإبداعي ', "Quran text: the Tanzil project (Tanzil.net) — Creative Commons ") +
                L.pick('بنسبة المصنف 3.0.', "Attribution 3.0."),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              ),
            );
          }
          final ayah = ayahs[i];
          final key = _itemKeys.putIfAbsent(ayah.number, () => GlobalKey());
          final highlight = ayah.number == _currentAyah;
          return GestureDetector(
            onLongPress: () => _showAyahSheet(ayah),
            child: Container(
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
            ),
          );
        },
      ),
    );
  }

  Future<void> _loadTafsir() async {
    if (_tafsir != null) return;
    final raw = await DefaultAssetBundle.of(context)
        .loadString('assets/tafsir/muyassar.json');
    final data = jsonDecode(raw) as Map<String, dynamic>;
    final surahs = data['surahs'] as List;
    final entry = surahs.firstWhere(
      (e) => (e as Map<String, dynamic>)['n'] == _surah.number,
      orElse: () => null,
    ) as Map<String, dynamic>?;
    final map = <int, String>{};
    if (entry != null) {
      for (final a in entry['ayahs'] as List) {
        final m = a as Map<String, dynamic>;
        map[(m['a'] as num).toInt()] = m['t'] as String? ?? '';
      }
    }
    if (mounted) setState(() => _tafsir = map);
  }

  Future<void> _showTafsir(_Ayah ayah) async {
    await _loadTafsir();
    if (!mounted) return;
    final text = _tafsir?[ayah.number] ?? '';
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          L.pick('التفسير الميسر · ${_surah.name}: ${_arabicNumber(ayah.number)}', "Muyassar tafsir · ${_surah.name}: ${_arabicNumber(ayah.number)}"),
          style: GoogleFonts.cairo(fontSize: 15),
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: SelectableText(
              text.isEmpty ? L.pick('مفيش تفسير لهذه الآية في الملف.', "There is no tafsir for this verse in the file.") : text,
              style: GoogleFonts.amiri(fontSize: 17, height: 1.9),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(L.pick('تمام', "OK"), style: GoogleFonts.cairo()),
          ),
        ],
      ),
    );
  }

  /// Long-press menu for one ayah: the reference and a copy that carries it.
  void _showAyahSheet(_Ayah ayah) {
    final reference = '${_surah.name}: ${_arabicNumber(ayah.number)}';
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Text(
                reference,
                style: GoogleFonts.cairo(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.copy_rounded),
              title: Text(L.pick('انسخ الآية مع المرجع', "Copy the verse with its reference"),
                  style: GoogleFonts.cairo()),
              onTap: () async {
                await Clipboard.setData(
                  ClipboardData(text: '${ayah.text} ﴿$reference﴾'),
                );
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(L.pick('اتنسخت مع المرجع', "Copied with its reference"))),
                  );
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.menu_book_rounded),
              title: Text(L.pick('التفسير الميسر', "Muyassar tafsir"), style: GoogleFonts.cairo()),
              subtitle: Text(
                L.pick('تفسير الآية، متاح بدون إنترنت', "The tafsir of the verse, available offline"),
                style: GoogleFonts.cairo(fontSize: 12),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _showTafsir(ayah);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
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

final List<String> _surahRevelation = [
  L.pick('مكية', "Meccan"), L.pick('مدنية', "Medinan"), L.pick('مدنية', "Medinan"), L.pick('مدنية', "Medinan"), L.pick('مدنية', "Medinan"), L.pick('مكية', "Meccan"),
  L.pick('مكية', "Meccan"), L.pick('مدنية', "Medinan"), L.pick('مدنية', "Medinan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"),
  L.pick('مدنية', "Medinan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"),
  L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مدنية', "Medinan"), L.pick('مكية', "Meccan"), L.pick('مدنية', "Medinan"),
  L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"),
  L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مدنية', "Medinan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"),
  L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"),
  L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مدنية', "Medinan"), L.pick('مدنية', "Medinan"),
  L.pick('مدنية', "Medinan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"),
  L.pick('مدنية', "Medinan"), L.pick('مكية', "Meccan"), L.pick('مدنية', "Medinan"), L.pick('مدنية', "Medinan"), L.pick('مدنية', "Medinan"), L.pick('مدنية', "Medinan"),
  L.pick('مدنية', "Medinan"), L.pick('مدنية', "Medinan"), L.pick('مدنية', "Medinan"), L.pick('مدنية', "Medinan"), L.pick('مدنية', "Medinan"), L.pick('مدنية', "Medinan"),
  L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"),
  L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مدنية', "Medinan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"),
  L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"),
  L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"),
  L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"),
  L.pick('مكية', "Meccan"), L.pick('مدنية', "Medinan"), L.pick('مدنية', "Medinan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"),
  L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"),
  L.pick('مكية', "Meccan"), L.pick('مدنية', "Medinan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"), L.pick('مكية', "Meccan"),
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
