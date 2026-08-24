import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/zekr.dart';
import '../theme/app_theme.dart';

class ZekrCard extends StatefulWidget {
  final Zekr zekr;
  final double fontSize;
  final TextAlign textAlign;
  final bool showDragHandle;
  final int? dragIndex;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onReset;
  final VoidCallback onMove;

  const ZekrCard({
    super.key,
    required this.zekr,
    required this.fontSize,
    required this.textAlign,
    this.showDragHandle = false,
    this.dragIndex,
    required this.onTap,
    required this.onLongPress,
    required this.onEdit,
    required this.onDelete,
    required this.onReset,
    required this.onMove,
  });

  @override
  State<ZekrCard> createState() => _ZekrCardState();
}

class _ZekrCardState extends State<ZekrCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.97).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _handleTap() async {
    if (widget.zekr.isCompleted) return;
    HapticFeedback.lightImpact();
    await _pulseController.forward();
    await _pulseController.reverse();
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final zekr = widget.zekr;
    final isCompleted = zekr.isCompleted;

    return ScaleTransition(
      scale: _scaleAnimation,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.showDragHandle ? null : _handleTap,
          onLongPress: widget.showDragHandle ? null : widget.onLongPress,
          borderRadius: BorderRadius.circular(24),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: isCompleted
                    ? (isDark
                        ? [
                            AppColors.accentGreen.withValues(alpha: 0.2),
                            AppColors.darkCard,
                          ]
                        : [
                            AppColors.softGreen,
                            Colors.white,
                          ])
                    : (isDark
                        ? [AppColors.darkCard, AppColors.darkSurface]
                        : [
                            Colors.white,
                            AppColors.softGreen.withValues(alpha: 0.3),
                          ]),
              ),
              boxShadow: [
                BoxShadow(
                  color: isDark
                      ? Colors.black.withValues(alpha: 0.3)
                      : AppColors.primaryGreen.withValues(alpha: 0.1),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
              border: Border.all(
                color: isCompleted
                    ? AppColors.accentGreen.withValues(alpha: 0.5)
                    : (isDark
                        ? AppColors.accentGreen.withValues(alpha: 0.12)
                        : AppColors.accentGreen.withValues(alpha: 0.15)),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (widget.showDragHandle && widget.dragIndex != null)
                        ReorderableDragStartListener(
                          index: widget.dragIndex!,
                          child: Padding(
                            padding: const EdgeInsets.only(left: 8, top: 4),
                            child: Icon(
                              Icons.drag_handle,
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.45),
                            ),
                          ),
                        ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              zekr.title,
                              style: GoogleFonts.cairo(
                                fontSize: widget.fontSize - 1,
                                fontWeight: FontWeight.bold,
                                color: isCompleted
                                    ? AppColors.accentGreen
                                    : theme.colorScheme.onSurface,
                              ),
                              textAlign: widget.textAlign,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              zekr.text,
                              style: GoogleFonts.amiri(
                                fontSize: widget.fontSize,
                                height: 1.8,
                                color: theme.colorScheme.onSurface
                                    .withValues(alpha: isCompleted ? 0.6 : 0.85),
                              ),
                              textAlign: widget.textAlign,
                            ),
                          ],
                        ),
                      ),
                      PopupMenuButton<String>(
                        icon: Icon(
                          Icons.more_vert,
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.45),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        onSelected: (value) {
                          switch (value) {
                            case 'edit':
                              widget.onEdit();
                            case 'move':
                              widget.onMove();
                            case 'reset':
                              widget.onReset();
                            case 'delete':
                              widget.onDelete();
                          }
                        },
                        itemBuilder: (context) => [
                          _menuItem(Icons.edit_outlined, 'تعديل', 'edit', theme),
                          _menuItem(
                              Icons.drive_file_move_outline, 'نقل', 'move', theme),
                          _menuItem(
                              Icons.refresh, 'إعادة العداد', 'reset', theme),
                          _menuItem(Icons.delete_outline, 'حذف', 'delete', theme,
                              isDestructive: true),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(
                              begin: 0,
                              end: zekr.progress,
                            ),
                            duration: const Duration(milliseconds: 400),
                            curve: Curves.easeOutCubic,
                            builder: (context, value, _) {
                              return LinearProgressIndicator(
                                value: value,
                                minHeight: 8,
                                backgroundColor: isDark
                                    ? const Color(0xFF2E4A35)
                                    : const Color(0xFFC8E6C9),
                              );
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isCompleted
                              ? AppColors.accentGreen.withValues(alpha: 0.2)
                              : (isDark
                                  ? AppColors.primaryGreen.withValues(alpha: 0.3)
                                  : AppColors.softGreen),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isCompleted)
                              const Padding(
                                padding: EdgeInsets.only(left: 4),
                                child: Icon(
                                  Icons.check_circle,
                                  size: 18,
                                  color: AppColors.accentGreen,
                                ),
                              ),
                            Text(
                              isCompleted
                                  ? 'تم'
                                  : '${zekr.remaining} / ${zekr.repeat}',
                              style: GoogleFonts.cairo(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: isCompleted
                                    ? AppColors.accentGreen
                                    : theme.colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  PopupMenuItem<String> _menuItem(
    IconData icon,
    String label,
    String value,
    ThemeData theme, {
    bool isDestructive = false,
  }) {
    return PopupMenuItem(
      value: value,
      child: Row(
        children: [
          Icon(
            icon,
            size: 20,
            color: isDestructive
                ? theme.colorScheme.error
                : theme.colorScheme.primary,
          ),
          const SizedBox(width: 12),
          Text(label, style: GoogleFonts.cairo()),
        ],
      ),
    );
  }
}
