import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../l10n/app_strings.dart';
import '../models/app_settings.dart';
import '../models/section.dart';
import '../models/zekr.dart';
import '../services/storage_service.dart';
import 'azkar_screen.dart';

/// Search across every dhikr he has, in every section, from the home screen.
///
/// It searches the words of the dhikr and the section they belong to, and it
/// keeps the query in memory only: this is a way in, not a record of what he
/// was looking for.
class SearchScreen extends StatefulWidget {
  final AppSettings settings;

  const SearchScreen({super.key, required this.settings});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();
  final _storage = StorageService.instance;
  List<Section> _sections = const [];
  String _query = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final sections = await _storage.loadSections();
    if (!mounted) return;
    setState(() {
      _sections = sections;
      _loading = false;
    });
  }

  /// Every dhikr whose text or section matches, with the section it came from.
  List<({Section section, Zekr zekr})> get _results {
    final q = _query.trim();
    if (q.isEmpty) return const [];
    final out = <({Section section, Zekr zekr})>[];
    for (final section in _sections) {
      for (final zekr in section.azkar) {
        if (zekr.text.contains(q) ||
            zekr.title.contains(q) ||
            section.name.contains(q)) {
          out.add((section: section, zekr: zekr));
        }
      }
    }
    return out;
  }

  /// Arabic text is written with and without the hamza and the dots that the
  /// search box never gets right, so a plain match is tried first and then a
  /// looser one that ignores the small marks.
  String _normalise(String s) => s
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll(RegExp('[\u064B-\u0652\u0640]'), '');

  List<({Section section, Zekr zekr})> get _looseResults {
    final q = _normalise(_query.trim());
    if (q.isEmpty) return const [];
    final out = <({Section section, Zekr zekr})>[];
    for (final section in _sections) {
      for (final zekr in section.azkar) {
        if (_normalise(zekr.text).contains(q) ||
            _normalise(zekr.title).contains(q) ||
            _normalise(section.name).contains(q)) {
          out.add((section: section, zekr: zekr));
        }
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final results = _query.trim().isEmpty
        ? const <({Section section, Zekr zekr})>[]
        : (_results.isEmpty ? _looseResults : _results);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: theme.colorScheme.primary,
        foregroundColor: Colors.white,
        title: TextField(
          controller: _controller,
          autofocus: true,
          style: GoogleFonts.cairo(color: Colors.white, fontSize: 16),
          cursorColor: Colors.white,
          decoration: InputDecoration(
            border: InputBorder.none,
            hintText: L.pick('دوّر على ذكر...', 'Search the adhkar...'),
            hintStyle: GoogleFonts.cairo(color: Colors.white70),
          ),
          onChanged: (value) => setState(() => _query = value),
        ),
        actions: [
          if (_query.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () {
                _controller.clear();
                setState(() => _query = '');
              },
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : results.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      _query.trim().isEmpty
                          ? L.pick('اكتب كلمة من الذكر', 'Type a word from the dhikr')
                          : L.pick('مفيش نتائج', 'Nothing matched'),
                      textAlign: TextAlign.center,
                      style: GoogleFonts.cairo(color: theme.hintColor, fontSize: 15),
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
                  itemCount: results.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final hit = results[index];
                    return Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: theme.dividerColor),
                      ),
                      child: ListTile(
                        title: Text(
                          hit.zekr.title.isEmpty ? hit.section.name : hit.zekr.title,
                          style: GoogleFonts.cairo(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 4),
                            Text(
                              hit.zekr.text,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              textDirection: TextDirection.rtl,
                              style: GoogleFonts.notoNaskhArabic(fontSize: 16, height: 1.7),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              hit.section.name,
                              style: GoogleFonts.cairo(
                                fontSize: 12,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                        onTap: () => Navigator.push<void>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => AzkarScreen(
                              sectionId: hit.section.id,
                              settings: widget.settings,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
