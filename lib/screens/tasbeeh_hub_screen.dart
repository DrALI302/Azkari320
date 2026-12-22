import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/digital_counter_service.dart';
import '../widgets/digital_counter_screen.dart';
import 'salawat_screen.dart';
import 'tasbeeh_screen.dart';
import '../l10n/app_strings.dart';

/// One place for every counter in the app: the electronic tasbeeh, the salawat
/// counter, and his own adhkar with their own targets. The azkar drawer no
/// longer carries any of these, so this screen is the only entry point.
class TasbeehHubScreen extends StatefulWidget {
  const TasbeehHubScreen({super.key});

  @override
  State<TasbeehHubScreen> createState() => _TasbeehHubScreenState();
}

class _CustomCounter {
  final String id;
  final String title;
  final String text;
  final int target;

  const _CustomCounter({
    required this.id,
    required this.title,
    required this.text,
    required this.target,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'text': text,
        'target': target,
      };

  factory _CustomCounter.fromJson(Map<String, dynamic> json) => _CustomCounter(
        id: json['id'] as String,
        title: json['title'] as String,
        text: json['text'] as String,
        target: (json['target'] as num).toInt(),
      );
}

class _TasbeehHubScreenState extends State<TasbeehHubScreen> {
  static const _storeKey = 'custom_counters_v1';

  List<_CustomCounter> _custom = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storeKey);
    var list = <_CustomCounter>[];
    if (raw != null && raw.isNotEmpty) {
      try {
        list = (jsonDecode(raw) as List)
            .map((e) => _CustomCounter.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {
        list = [];
      }
    }
    if (!mounted) return;
    setState(() {
      _custom = list;
      _loading = false;
    });
  }

  Future<void> _save(List<_CustomCounter> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storeKey,
      jsonEncode(list.map((e) => e.toJson()).toList()),
    );
    if (!mounted) return;
    setState(() => _custom = list);
  }

  void _push(Widget page) {
    Navigator.push<void>(context, MaterialPageRoute(builder: (_) => page));
  }

  Future<void> _openCustom(_CustomCounter c) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => DigitalCounterScreen(
          title: c.title,
          dhikrText: c.text,
          service: DigitalCounterService(
            'custom_counter_${c.id}',
            defaultTarget: c.target,
          ),
          targetPresets: [c.target, c.target * 3, c.target * 10, 1000],
        ),
      ),
    );
    if (mounted) await _load();
  }

  Future<void> _addOrEdit([_CustomCounter? existing]) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final textCtrl = TextEditingController(text: existing?.text ?? '');
    final targetCtrl =
        TextEditingController(text: (existing?.target ?? 33).toString());

    final result = await showDialog<_CustomCounter>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? L.pick('ذكر جديد', "New dhikr") : L.pick('تعديل الذكر', "Edit the dhikr"),
            style: GoogleFonts.cairo()),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: InputDecoration(labelText: L.pick('الاسم', "Name")),
                style: GoogleFonts.cairo(),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: textCtrl,
                maxLines: 2,
                decoration: InputDecoration(labelText: L.pick('الذكر', "The dhikr")),
                style: GoogleFonts.cairo(),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: targetCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: L.pick('الهدف (عدد المرات)', "Target (number of counts)")),
                style: GoogleFonts.cairo(),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(L.pick('إلغاء', "Cancel"), style: GoogleFonts.cairo()),
          ),
          FilledButton(
            onPressed: () {
              final title = titleCtrl.text.trim();
              final text = textCtrl.text.trim();
              final target = int.tryParse(targetCtrl.text.trim()) ?? 0;
              if (title.isEmpty || text.isEmpty || target <= 0) return;
              Navigator.pop(
                ctx,
                _CustomCounter(
                  id: existing?.id ??
                      DateTime.now().millisecondsSinceEpoch.toString(),
                  title: title,
                  text: text,
                  target: target,
                ),
              );
            },
            child: Text(L.pick('حفظ', "Save"), style: GoogleFonts.cairo()),
          ),
        ],
      ),
    );

    if (result == null) return;
    final list = [..._custom];
    final index = list.indexWhere((e) => e.id == result.id);
    if (index >= 0) {
      list[index] = result;
    } else {
      list.add(result);
    }
    await _save(list);
  }

  Future<void> _delete(_CustomCounter c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(L.pick('حذف «${c.title}»؟', "Delete \"${c.title}\"?"), style: GoogleFonts.cairo()),
        content: Text(L.pick('العداد نفسه هيتشال، بس مش هيتمسح أي ذكر من الأقسام.', "The counter itself is removed, but no entry is deleted from your sections."),
            style: GoogleFonts.cairo(fontSize: 13)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(L.pick('إلغاء', "Cancel"), style: GoogleFonts.cairo()),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(L.pick('احذف', "Delete"), style: GoogleFonts.cairo()),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _save(_custom.where((e) => e.id != c.id).toList());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(L.pick('التسبيح', "Tasbeeh"))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addOrEdit(),
        icon: const Icon(Icons.add_rounded),
        label: Text(L.pick('ذكر جديد', "New dhikr"), style: GoogleFonts.cairo()),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          _HubCard(
            title: L.pick('المسبحة الإلكترونية', "The digital counter"),
            subtitle: L.pick('عدّاد بلمسة، بهدف ٣٣ أو ٩٩ أو ١٠٠', "One-tap counting, with a target of 33, 99 or 100"),
            icon: Icons.fingerprint_rounded,
            onTap: () => _push(const TasbeehScreen()),
          ),
          const SizedBox(height: 12),
          _HubCard(
            title: L.pick('عداد الصلاة على النبي', "Salawat counter"),
            subtitle: L.pick('عدّاد منفصل للصلاة على النبي ﷺ', "A separate counter for salawat on the Prophet ﷺ"),
            icon: Icons.favorite_rounded,
            onTap: () => _push(const SalawatScreen()),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: Text(
                  L.pick('أذكاري الخاصة', "My own azkar"),
                  style: GoogleFonts.cairo(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '${_custom.length}',
                style: GoogleFonts.cairo(
                  fontSize: 13,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_custom.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  L.pick('لسه مفيش أذكار خاصة. اضغط «ذكر جديد» واكتب الذكر والهدف، ', "No azkar of your own yet. Tap \"New dhikr\", write the dhikr and the target, ") +
                  L.pick('وهيظهر هنا بعدّاد خاص بيه.', "and it appears here with its own counter."),
                  style: GoogleFonts.cairo(fontSize: 13, height: 1.7),
                ),
              ),
            )
          else
            for (final c in _custom)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  onTap: () => _openCustom(c),
                  leading: CircleAvatar(
                    backgroundColor: scheme.primaryContainer,
                    child: Icon(Icons.repeat_rounded,
                        color: scheme.onPrimaryContainer),
                  ),
                  title: Text(
                    c.title,
                    style: GoogleFonts.cairo(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    L.pick('${c.text} · الهدف ${c.target}', "${c.text} · target ${c.target}"),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.cairo(fontSize: 12),
                  ),
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) {
                      if (v == 'edit') _addOrEdit(c);
                      if (v == 'delete') _delete(c);
                    },
                    itemBuilder: (ctx) => [
                      PopupMenuItem(value: 'edit', child: Text(L.pick('تعديل', "Edit"))),
                      PopupMenuItem(value: 'delete', child: Text(L.pick('حذف', "Delete"))),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _HubCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  const _HubCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: ListTile(
        onTap: onTap,
        leading: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: scheme.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: scheme.primary),
        ),
        title: Text(
          title,
          style: GoogleFonts.cairo(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(subtitle, style: GoogleFonts.cairo(fontSize: 12)),
        trailing: const Icon(Icons.chevron_left_rounded),
      ),
    );
  }
}
