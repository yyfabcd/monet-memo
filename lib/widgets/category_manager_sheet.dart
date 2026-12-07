import 'package:flutter/material.dart';

import '../models/memo_models.dart';
import '../state/memo_controller.dart';
import '../theme/monet_theme.dart';
import 'motion_widgets.dart';

/// 分类管理弹窗（自由新增、重命名、更换 8 款莫奈色板、安全删除）
Future<void> showCategoryManagerSheet(
  BuildContext context,
  MemoController controller,
) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => _CategoryManagerSheet(controller: controller),
  );
}

class _CategoryManagerSheet extends StatefulWidget {
  final MemoController controller;

  const _CategoryManagerSheet({required this.controller});

  @override
  State<_CategoryManagerSheet> createState() => _CategoryManagerSheetState();
}

class _CategoryManagerSheetState extends State<_CategoryManagerSheet> {
  Future<void> _openEditor({MemoCategory? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    int pickedPalette =
        existing?.paletteIndex ??
        (widget.controller.categories.length % MonetPalette.swatches.length);

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: Text(
                existing == null ? '新建分类' : '编辑分类',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: MonetPalette.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: MonetPalette.divider),
                      ),
                      child: TextField(
                        controller: nameCtrl,
                        autofocus: true,
                        maxLength: 12,
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          counterText: '',
                          hintText: '输入分类名称',
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      '选择颜色：',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: MonetPalette.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: MonetPalette.swatches.map((sw) {
                        final selected = sw.index == pickedPalette;
                        return ScaleTap(
                          onTap: () =>
                              setDialogState(() => pickedPalette = sw.index),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            width: 112,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: sw.background,
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(
                                color: selected
                                    ? MonetPalette.ink
                                    : Colors.transparent,
                                width: 1.8,
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    sw.name,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: selected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: sw.foreground,
                                    ),
                                  ),
                                ),
                                if (selected)
                                  Icon(
                                    Icons.check_rounded,
                                    size: 15,
                                    color: sw.foreground,
                                  ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text(
                    '取消',
                    style: TextStyle(color: MonetPalette.inkMuted),
                  ),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: MonetPalette.ink,
                    foregroundColor: MonetPalette.canvas,
                    elevation: 0,
                  ),
                  onPressed: () async {
                    final name = nameCtrl.text.trim();
                    if (name.isEmpty) return;
                    Navigator.pop(ctx);
                    if (existing == null) {
                      await widget.controller.createCategory(
                        name,
                        pickedPalette,
                      );
                    } else {
                      await widget.controller.editCategory(
                        existing.copyWith(
                          name: name,
                          paletteIndex: pickedPalette,
                        ),
                      );
                    }
                  },
                  child: const Text('保存'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final categories = widget.controller.categories;
        final counts = widget.controller.categoryCounts;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Text(
                      '管理分类',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: MonetPalette.ink,
                      ),
                    ),
                    const Spacer(),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: MonetPalette.ink,
                        foregroundColor: MonetPalette.canvas,
                        elevation: 0,
                        visualDensity: VisualDensity.compact,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () => _openEditor(),
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('新建分类', style: TextStyle(fontSize: 12.5)),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  '删除分类不会删除笔记，原分类下的笔记会退回「未分类」。',
                  style: TextStyle(fontSize: 12, color: MonetPalette.inkMuted),
                ),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(context).size.height * 0.5,
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: categories.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (ctx, i) {
                      final cat = categories[i];
                      final sw = cat.swatch;
                      final count = counts[cat.id] ?? 0;
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: sw.background,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    cat.name,
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                      color: sw.foreground,
                                    ),
                                  ),
                                  Text(
                                    '$count 条',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: sw.foreground.withValues(
                                        alpha: 0.75,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              onPressed: () => _openEditor(existing: cat),
                              icon: Icon(
                                Icons.edit_outlined,
                                size: 18,
                                color: sw.foreground,
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              onPressed: () async {
                                await widget.controller.removeCategory(cat.id);
                              },
                              icon: Icon(
                                Icons.delete_outline,
                                size: 18,
                                color: sw.foreground,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
