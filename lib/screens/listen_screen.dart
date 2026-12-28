import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:google_fonts/google_fonts.dart';

import '../l10n/app_strings.dart';
import '../models/section.dart';
import '../models/zekr.dart';

/// The adhkar read out loud, one line after another, with the line being read
/// lit up.
///
/// The voice is the phone's own Arabic one: nothing is streamed, nothing is
/// bundled, and there is no recording to license. If the phone has no Arabic
/// voice installed the screen says so and points at the system setting instead
/// of sitting there silently.
class ListenScreen extends StatefulWidget {
  final Section section;

  const ListenScreen({super.key, required this.section});

  @override
  State<ListenScreen> createState() => _ListenScreenState();
}

class _ListenScreenState extends State<ListenScreen> {
  final _tts = FlutterTts();
  final _scroll = ScrollController();
  final _keys = <GlobalKey>[];

  List<Zekr> _lines = const [];
  int _index = 0;
  bool _playing = false;
  bool _voiceReady = false;
  bool _checked = false;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _lines = widget.section.azkar.where((z) => z.text.trim().isNotEmpty).toList();
    _keys.addAll(List.generate(_lines.length, (_) => GlobalKey()));
    _prepare();
  }

  @override
  void dispose() {
    _tts.stop();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _prepare() async {
    try {
      final languages = await _tts.getLanguages;
      final list = (languages is List) ? languages.map((e) => e.toString()).toList() : <String>[];
      final hasArabic = list.any((l) => l.toLowerCase().startsWith('ar'));
      await _tts.setLanguage('ar-SA');
      await _tts.setSpeechRate(0.42);
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);
      await _tts.awaitSpeakCompletion(true);
      if (!mounted) return;
      setState(() {
        _voiceReady = hasArabic;
        _checked = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _voiceReady = false;
        _checked = true;
      });
    }
  }

  Future<void> _playFrom(int index) async {
    if (!_voiceReady || _lines.isEmpty) return;
    setState(() {
      _playing = true;
      _finished = false;
      _index = index;
    });
    for (var i = index; i < _lines.length; i++) {
      if (!mounted || !_playing) return;
      setState(() => _index = i);
      _scrollTo(i);
      final zekr = _lines[i];
      // A dhikr repeated thirty-three times is read once: listening is for
      // following the words, and thirty-three repetitions would be a recital
      // of the count rather than the dhikr.
      try {
        await _tts.speak(zekr.text);
      } catch (_) {
        break;
      }
    }
    if (!mounted) return;
    setState(() {
      _playing = false;
      _finished = true;
    });
  }

  void _scrollTo(int index) {
    if (index >= _keys.length) return;
    final ctx = _keys[index].currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      duration: const Duration(milliseconds: 400),
      alignment: 0.3,
    );
  }

  Future<void> _pause() async {
    setState(() => _playing = false);
    await _tts.stop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(L.pick('سماع: ${widget.section.name}', 'Listen: ${widget.section.name}')),
        backgroundColor: theme.colorScheme.primary,
        foregroundColor: Colors.white,
      ),
      body: !_checked
          ? const Center(child: CircularProgressIndicator())
          : !_voiceReady
              ? _noVoice(theme)
              : Column(
                  children: [
                    LinearProgressIndicator(
                      value: _lines.isEmpty ? 0 : (_index + 1) / _lines.length,
                      minHeight: 4,
                      backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.1),
                    ),
                    Expanded(
                      child: ListView.builder(
                        controller: _scroll,
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                        itemCount: _lines.length,
                        itemBuilder: (context, index) {
                          final current = index == _index;
                          return Padding(
                            key: _keys[index],
                            padding: const EdgeInsets.only(bottom: 14),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: current
                                    ? theme.colorScheme.primary.withValues(alpha: 0.10)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: current
                                      ? theme.colorScheme.primary.withValues(alpha: 0.5)
                                      : theme.dividerColor.withValues(alpha: 0.4),
                                ),
                              ),
                              child: Text(
                                _lines[index].text,
                                textDirection: TextDirection.rtl,
                                style: GoogleFonts.notoNaskhArabic(
                                  fontSize: current ? 21 : 18,
                                  height: 1.9,
                                  color: current
                                      ? theme.colorScheme.onSurface
                                      : theme.hintColor,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            IconButton(
                              tooltip: L.pick('السابق', 'Previous'),
                              onPressed: () {
                                _pause();
                                if (_index > 0) _playFrom(_index - 1);
                              },
                              icon: const Icon(Icons.skip_previous_rounded),
                              iconSize: 32,
                            ),
                            FilledButton.icon(
                              onPressed: () {
                                if (_playing) {
                                  _pause();
                                } else {
                                  _playFrom(_finished ? 0 : _index);
                                }
                              },
                              icon: Icon(
                                _playing
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                              ),
                              label: Text(
                                _playing
                                    ? L.pick('إيقاف مؤقت', 'Pause')
                                    : L.pick('تشغيل', 'Play'),
                                style: GoogleFonts.cairo(),
                              ),
                            ),
                            IconButton(
                              tooltip: L.pick('التالي', 'Next'),
                              onPressed: () {
                                _pause();
                                if (_index + 1 < _lines.length) {
                                  _playFrom(_index + 1);
                                }
                              },
                              icon: const Icon(Icons.skip_next_rounded),
                              iconSize: 32,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _noVoice(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.record_voice_over_outlined,
              size: 56, color: theme.colorScheme.primary),
          const SizedBox(height: 16),
          Text(
            L.pick(
              'الموبايل مفيش عليه صوت عربي. نزّل صوت عربي من إعدادات الجهاز (اللغة والإدخال ← تحويل النص لكلام)، وبعدين ارجع هنا.',
              'This phone has no Arabic voice installed. Add one in the system settings (Language and input → Text-to-speech), then come back here.',
            ),
            textAlign: TextAlign.center,
            style: GoogleFonts.cairo(fontSize: 15, height: 1.7),
          ),
          const SizedBox(height: 8),
          Text(
            L.pick('مفيش حاجة بتتنزّل من النت هنا — الصوت من الجهاز نفسه.',
                'Nothing is downloaded here: the voice is the phone\'s own.'),
            textAlign: TextAlign.center,
            style: GoogleFonts.cairo(fontSize: 12, color: theme.hintColor),
          ),
        ],
      ),
    );
  }
}
