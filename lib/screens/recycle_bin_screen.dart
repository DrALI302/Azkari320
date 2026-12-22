import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/storage_service.dart';
import '../services/trash_service.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/empty_state.dart';
import '../l10n/app_strings.dart';

class RecycleBinScreen extends StatefulWidget {
  const RecycleBinScreen({super.key});

  @override
  State<RecycleBinScreen> createState() => _RecycleBinScreenState();
}

class _RecycleBinScreenState extends State<RecycleBinScreen>
    with SingleTickerProviderStateMixin {
  final _trash = TrashService.instance;
  final _storage = StorageService.instance;

  late TabController _tabController;
  List<TrashedSection> _sections = [];
  List<TrashedZekr> _azkar = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final sections = await _trash.loadTrashedSections();
    final azkar = await _trash.loadTrashedAzkar();
    if (!mounted) return;
    setState(() {
      _sections = sections;
      _azkar = azkar;
      _isLoading = false;
    });
  }

  String _relativeTime(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return L.pick('الآن', "Just now");
    if (diff.inMinutes < 60) return L.pick('منذ ${diff.inMinutes} دقيقة', "${diff.inMinutes} minutes ago");
    if (diff.inHours < 24) return L.pick('منذ ${diff.inHours} ساعة', "${diff.inHours} hours ago");
    return L.pick('منذ ${diff.inDays} يوم', "${diff.inDays} days ago");
  }

  Future<void> _restoreSection(TrashedSection entry) async {
    final section = await _trash.restoreSection(entry.trashId);
    if (section == null || !mounted) return;
    await _storage.addSection(section);
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(L.pick('تمت استعادة "${section.name}"', "Restored \"${section.name}\""))),
    );
  }

  Future<void> _restoreZekr(TrashedZekr entry) async {
    final restored = await _trash.restoreZekr(entry.trashId);
    if (restored == null || !mounted) return;
    await _storage.restoreZekrIntoSection(
      sectionId: restored.sectionId,
      sectionName: restored.sectionName,
      zekr: restored.zekr,
    );
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(L.pick('تمت استعادة "${restored.zekr.title}"', "Restored \"${restored.zekr.title}\""))),
    );
  }

  Future<void> _deleteSectionForever(TrashedSection entry) async {
    final confirmed = await showConfirmDialog(
      context: context,
      title: L.pick('حذف نهائي', "Delete for good"),
      message: L.pick('سيتم حذف "${entry.section.name}" نهائياً ولا يمكن التراجع.', "\"${entry.section.name}\" will be deleted for good and this cannot be undone."),
      confirmLabel: L.pick('حذف نهائياً', "Delete for good"),
    );
    if (confirmed != true) return;
    await _trash.permanentlyDeleteSection(entry.trashId);
    await _load();
  }

  Future<void> _deleteZekrForever(TrashedZekr entry) async {
    final confirmed = await showConfirmDialog(
      context: context,
      title: L.pick('حذف نهائي', "Delete for good"),
      message: L.pick('سيتم حذف "${entry.zekr.title}" نهائياً ولا يمكن التراجع.', "\"${entry.zekr.title}\" will be deleted for good and this cannot be undone."),
      confirmLabel: L.pick('حذف نهائياً', "Delete for good"),
    );
    if (confirmed != true) return;
    await _trash.permanentlyDeleteZekr(entry.trashId);
    await _load();
  }

  Future<void> _emptyTrash() async {
    if (_sections.isEmpty && _azkar.isEmpty) return;
    final confirmed = await showConfirmDialog(
      context: context,
      title: L.pick('إفراغ السلة', "Empty the bin"),
      message: L.pick('سيتم حذف جميع العناصر في السلة نهائياً ولا يمكن التراجع.', "Every item in the bin will be deleted for good and this cannot be undone."),
      confirmLabel: L.pick('إفراغ السلة', "Empty the bin"),
    );
    if (confirmed != true) return;
    await _trash.emptyTrash();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(L.pick('سلة المحذوفات', "Recycle bin")),
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: L.pick('أقسام (${_sections.length})', "Sections (${_sections.length})")),
            Tab(text: L.pick('أذكار (${_azkar.length})', "Azkar (${_azkar.length})")),
          ],
        ),
        actions: [
          IconButton(
            tooltip: L.pick('إفراغ السلة', "Empty the bin"),
            onPressed: _emptyTrash,
            icon: const Icon(Icons.delete_forever_outlined),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _sections.isEmpty
                    ? EmptyState(
                        icon: Icons.folder_delete_outlined,
                        title: L.pick('لا توجد أقسام محذوفة', "No deleted sections"),
                        subtitle: L.pick('الأقسام المحذوفة تظهر هنا لمدة ٣٠ يوماً', "Deleted sections stay here for 30 days"),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(20),
                        itemCount: _sections.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final entry = _sections[index];
                          return _TrashCard(
                            title: entry.section.name,
                            subtitle:
                                L.pick('${entry.section.azkar.length} ذكر • ${_relativeTime(entry.deletedAt)}', "${entry.section.azkar.length} entries • ${_relativeTime(entry.deletedAt)}"),
                            onRestore: () => _restoreSection(entry),
                            onDeleteForever: () => _deleteSectionForever(entry),
                          );
                        },
                      ),
                _azkar.isEmpty
                    ? EmptyState(
                        icon: Icons.delete_outline,
                        title: L.pick('لا توجد أذكار محذوفة', "No deleted azkar"),
                        subtitle: L.pick('الأذكار المحذوفة تظهر هنا لمدة ٣٠ يوماً', "Deleted azkar stay here for 30 days"),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(20),
                        itemCount: _azkar.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final entry = _azkar[index];
                          return _TrashCard(
                            title: entry.zekr.title,
                            subtitle:
                                L.pick('من "${entry.sectionName}" • ${_relativeTime(entry.deletedAt)}', "From \"${entry.sectionName}\" • ${_relativeTime(entry.deletedAt)}"),
                            onRestore: () => _restoreZekr(entry),
                            onDeleteForever: () => _deleteZekrForever(entry),
                          );
                        },
                      ),
              ],
            ),
    );
  }
}

class _TrashCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback onRestore;
  final VoidCallback onDeleteForever;

  const _TrashCard({
    required this.title,
    required this.subtitle,
    required this.onRestore,
    required this.onDeleteForever,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: GoogleFonts.cairo(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: GoogleFonts.cairo(
                fontSize: 12,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onDeleteForever,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: theme.colorScheme.error,
                      side: BorderSide(color: theme.colorScheme.error),
                    ),
                    icon: const Icon(Icons.delete_forever_outlined, size: 18),
                    label: Text(L.pick('حذف نهائي', "Delete for good")),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onRestore,
                    icon: const Icon(Icons.restore_rounded, size: 18),
                    label: Text(L.pick('استعادة', "Restore")),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
