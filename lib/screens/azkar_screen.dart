import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/app_settings.dart';
import '../models/section.dart';
import '../models/zekr.dart';
import '../services/storage_service.dart';
import '../widgets/add_zekr_sheet.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/empty_state.dart';
import '../widgets/move_zekr_sheet.dart';
import '../widgets/zekr_card.dart';

class AzkarScreen extends StatefulWidget {
  final String sectionId;
  final AppSettings settings;

  const AzkarScreen({
    super.key,
    required this.sectionId,
    required this.settings,
  });

  @override
  State<AzkarScreen> createState() => _AzkarScreenState();
}

class _AzkarScreenState extends State<AzkarScreen> {
  final _storage = StorageService.instance;
  Section? _section;
  List<Section> _allSections = [];
  bool _isLoading = true;
  bool _isReorderMode = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final section = await _storage.getSectionById(widget.sectionId);
    final sections = await _storage.loadSections();
    if (!mounted) return;
    setState(() {
      _section = section;
      _allSections = sections;
      _isLoading = false;
    });
  }

  List<Zekr> get _displayAzkar {
    if (_section == null) return [];
    if (_isReorderMode || !widget.settings.hideCompleted) {
      return _section!.azkar;
    }
    return _section!.azkar.where((z) => z.remaining > 0).toList();
  }

  Future<void> _persistSection() async {
    if (_section == null) return;
    await _storage.updateSection(_section!);
  }

  Future<void> _addZekr() async {
    final result = await showZekrSheet(context: context);
    if (result == null || _section == null) return;

    final zekr = Zekr(
      id: StorageService.generateId(),
      title: result.title,
      text: result.text,
      repeat: result.repeat,
    );

    setState(() => _section!.azkar.add(zekr));
    await _persistSection();
  }

  Future<void> _editZekr(Zekr zekr) async {
    final result = await showZekrSheet(
      context: context,
      title: 'تعديل الذكر',
      initialTitle: zekr.title,
      initialText: zekr.text,
      initialRepeat: zekr.repeat,
      confirmLabel: 'حفظ',
      showRepeatField: true,
    );
    if (result == null || _section == null) return;

    setState(() {
      zekr.title = result.title;
      zekr.text = result.text;
      final completed = zekr.repeat - zekr.remaining;
      zekr.repeat = result.repeat;
      zekr.remaining = (result.repeat - completed).clamp(0, result.repeat);
    });
    await _persistSection();
  }

  Future<void> _deleteZekr(Zekr zekr) async {
    final confirmed = await showConfirmDialog(
      context: context,
      title: 'حذف الذكر',
      message: 'هل أنت متأكد من حذف "${zekr.title}"؟',
    );

    if (confirmed != true || _section == null) return;

    setState(() {
      _section!.azkar.removeWhere((z) => z.id == zekr.id);
    });
    await _persistSection();
  }

  Future<void> _resetZekrCounter(Zekr zekr) async {
    setState(() => zekr.resetCounter());
    await _persistSection();
  }

  Future<void> _resetAllCounters() async {
    if (_section == null) return;

    final confirmed = await showConfirmDialog(
      context: context,
      title: 'إعادة تعيين العدادات',
      message: 'هل تريد إعادة جميع العدادات في هذا القسم؟',
      confirmLabel: 'إعادة التعيين',
      confirmColor: Theme.of(context).colorScheme.primary,
    );

    if (confirmed != true) return;

    setState(() {
      for (final zekr in _section!.azkar) {
        zekr.resetCounter();
      }
    });
    await _persistSection();
  }

  Future<void> _decrementZekr(Zekr zekr) async {
    if (zekr.isCompleted) return;
    setState(() => zekr.decrement());
    await _persistSection();
  }

  Future<void> _incrementZekr(Zekr zekr) async {
    if (zekr.remaining >= zekr.repeat) return;
    HapticFeedback.mediumImpact();
    setState(() => zekr.increment());
    await _persistSection();
  }

  Future<void> _moveZekr(Zekr zekr) async {
    final targetSectionId = await showMoveZekrSheet(
      context: context,
      sections: _allSections,
      currentSectionId: widget.sectionId,
      zekrTitle: zekr.title,
    );

    if (targetSectionId == null || !mounted) return;

    final moved = await _storage.moveZekr(
      fromSectionId: widget.sectionId,
      toSectionId: targetSectionId,
      zekrId: zekr.id,
    );

    if (!moved || !mounted) return;

    final targetName = _allSections
        .firstWhere((s) => s.id == targetSectionId)
        .name;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('تم نقل "${zekr.title}" إلى $targetName')),
    );

    await _loadData();
  }

  void _onReorder(int oldIndex, int newIndex) {
    if (_section == null) return;

    setState(() {
      if (newIndex > oldIndex) newIndex--;
      final item = _section!.azkar.removeAt(oldIndex);
      _section!.azkar.insert(newIndex, item);
    });
  }

  Future<void> _finishReorder() async {
    setState(() => _isReorderMode = false);
    await _persistSection();
  }

  Widget _buildZekrCard(
    Zekr zekr, {
    bool showDragHandle = false,
    int? dragIndex,
  }) {
    return ZekrCard(
      zekr: zekr,
      fontSize: widget.settings.fontSize,
      textAlign: widget.settings.textAlign,
      showDragHandle: showDragHandle,
      dragIndex: dragIndex,
      onTap: () => _decrementZekr(zekr),
      onLongPress: () => _incrementZekr(zekr),
      onEdit: () => _editZekr(zekr),
      onDelete: () => _deleteZekr(zekr),
      onReset: () => _resetZekrCounter(zekr),
      onMove: () => _moveZekr(zekr),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('...')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_section == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('غير موجود')),
        body: const Center(child: Text('القسم غير موجود')),
      );
    }

    final section = _section!;
    final displayAzkar = _displayAzkar;
    final hiddenCount = widget.settings.hideCompleted
        ? section.azkar.where((z) => z.remaining <= 0).length
        : 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(section.name),
        actions: [
          if (section.azkar.length > 1)
            IconButton(
              tooltip: _isReorderMode ? 'إنهاء الترتيب' : 'ترتيب الأذكار',
              onPressed: () {
                if (_isReorderMode) {
                  _finishReorder();
                } else {
                  setState(() => _isReorderMode = true);
                }
              },
              icon: Icon(
                _isReorderMode ? Icons.check : Icons.reorder,
              ),
            ),
          if (section.azkar.isNotEmpty && !_isReorderMode)
            IconButton(
              tooltip: 'إعادة تعيين العدادات',
              onPressed: _resetAllCounters,
              icon: const Icon(Icons.refresh_rounded),
            ),
        ],
      ),
      floatingActionButton: _isReorderMode
          ? null
          : FloatingActionButton.extended(
              onPressed: _addZekr,
              icon: const Icon(Icons.add),
              label: const Text('ذكر جديد'),
            ),
      body: section.azkar.isEmpty
          ? EmptyState(
              icon: Icons.auto_stories_outlined,
              title: 'لا توجد أذكار',
              subtitle: 'أضف أذكاراً لهذا القسم وابدأ الذكر',
              actionLabel: 'إضافة ذكر',
              onAction: _addZekr,
            )
          : displayAzkar.isEmpty
              ? EmptyState(
                  icon: Icons.check_circle_outline,
                  title: 'أكملت جميع الأذكار',
                  subtitle: 'يمكنك إعادة العدادات أو إيقاف الإخفاء من الإعدادات',
                  actionLabel: 'إعادة العدادات',
                  onAction: _resetAllCounters,
                )
              : RefreshIndicator(
                  onRefresh: _loadData,
                  child: Column(
                    children: [
                      if (_isReorderMode)
                        MaterialBanner(
                          content: const Text('اسحب الأذكار لإعادة ترتيبها'),
                          leading: const Icon(Icons.drag_handle),
                          actions: [
                            TextButton(
                              onPressed: _finishReorder,
                              child: const Text('تم'),
                            ),
                          ],
                        ),
                      if (hiddenCount > 0 && !_isReorderMode)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: Chip(
                              avatar: const Icon(Icons.visibility_off, size: 16),
                              label: Text('$hiddenCount ذكر مخفي'),
                            ),
                          ),
                        ),
                      Expanded(
                        child: _isReorderMode
                            ? ReorderableListView.builder(
                                padding:
                                    const EdgeInsets.fromLTRB(20, 20, 20, 32),
                                itemCount: section.azkar.length,
                                onReorder: _onReorder,
                                proxyDecorator: (child, index, animation) {
                                  return AnimatedBuilder(
                                    animation: animation,
                                    builder: (context, child) {
                                      final scale = 1.0 +
                                          (animation.value * 0.03);
                                      return Transform.scale(
                                        scale: scale,
                                        child: Material(
                                          elevation: 6,
                                          borderRadius:
                                              BorderRadius.circular(24),
                                          child: child,
                                        ),
                                      );
                                    },
                                    child: child,
                                  );
                                },
                                itemBuilder: (context, index) {
                                  final zekr = section.azkar[index];
                                  return Padding(
                                    key: ValueKey(zekr.id),
                                    padding:
                                        const EdgeInsets.only(bottom: 14),
                                    child: _buildZekrCard(
                                      zekr,
                                      showDragHandle: true,
                                      dragIndex: index,
                                    ),
                                  );
                                },
                              )
                            : ListView.separated(
                                padding:
                                    const EdgeInsets.fromLTRB(20, 20, 20, 100),
                                itemCount: displayAzkar.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 14),
                                itemBuilder: (context, index) {
                                  final zekr = displayAzkar[index];
                                  return _buildZekrCard(zekr);
                                },
                              ),
                      ),
                    ],
                  ),
                ),
    );
  }
}
