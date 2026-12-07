import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/memo_models.dart';
import '../state/memo_controller.dart';
import '../theme/monet_theme.dart';
import '../utils/time_format.dart';
import '../widgets/category_manager_sheet.dart';
import '../widgets/motion_widgets.dart';

/// 第二页：「未分类」（纯粹分拣台：点击莫奈色块染色并顺滑切换下一张）
class TriageScreen extends StatefulWidget {
  final MemoController controller;

  const TriageScreen({super.key, required this.controller});

  @override
  State<TriageScreen> createState() => _TriageScreenState();
}

class _TriageScreenState extends State<TriageScreen> {
  int _skipOffset = 0;
  String? _lastClassifiedMemoId;
  Color? _tintingColor;
  bool _tintingOut = false;

  Future<void> _classifyCurrent(MemoItem current, MemoCategory cat) async {
    if (_tintingOut) return;
    HapticFeedback.selectionClick();

    // 先触发卡片染上对应莫奈色块并微缩淡出的过渡动画
    setState(() {
      _tintingColor = cat.swatch.background;
      _tintingOut = true;
    });

    await Future<void>.delayed(const Duration(milliseconds: 170));
    if (!mounted) return;

    await widget.controller.classifyMemo(current.id, cat.id);
    if (!mounted) return;
    setState(() {
      _tintingColor = null;
      _tintingOut = false;
      _skipOffset = 0;
      _lastClassifiedMemoId = current.id;
    });
  }

  Future<void> _undoLast() async {
    final lastId = _lastClassifiedMemoId;
    if (lastId == null) return;
    HapticFeedback.lightImpact();
    await widget.controller.classifyMemo(lastId, null);
    if (!mounted) return;
    setState(() => _lastClassifiedMemoId = null);
  }

  Future<void> _editMemoSheet(MemoItem item) async {
    final ctrl = TextEditingController(text: item.content);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '编辑内容',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: MonetPalette.ink,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: MonetPalette.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: MonetPalette.divider),
              ),
              child: TextField(
                controller: ctrl,
                autofocus: true,
                maxLines: 6,
                minLines: 3,
                decoration: const InputDecoration(border: InputBorder.none),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: MonetPalette.ink,
                foregroundColor: MonetPalette.canvas,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () async {
                final text = ctrl.text.trim();
                Navigator.pop(ctx);
                if (text.isNotEmpty) {
                  await widget.controller.updateContent(item.id, text);
                }
              },
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = widget.controller.uncategorizedMemos;
    final categories = widget.controller.categories;
    final counts = widget.controller.categoryCounts;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 顶栏
            Row(
              children: [
                const Text(
                  '未分类',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: MonetPalette.ink,
                  ),
                ),
                const SizedBox(width: 8),
                if (list.isNotEmpty)
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: MonetPalette.surfaceWarm,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${list.length} 条',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: MonetPalette.inkMuted,
                        ),
                      ),
                    ),
                  ),
                const Spacer(),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: _lastClassifiedMemoId != null
                      ? TextButton.icon(
                          key: const ValueKey('undo'),
                          onPressed: _undoLast,
                          icon: const Icon(Icons.undo_rounded, size: 15),
                          label: const Text(
                            '撤回',
                            style: TextStyle(fontSize: 12.5),
                          ),
                          style: TextButton.styleFrom(
                            foregroundColor: MonetPalette.inkMuted,
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
                TextButton.icon(
                  onPressed: () =>
                      showCategoryManagerSheet(context, widget.controller),
                  icon: const Icon(Icons.folder_outlined, size: 16),
                  label: const Text('管理分类', style: TextStyle(fontSize: 12.5)),
                  style: TextButton.styleFrom(
                    foregroundColor: MonetPalette.ink,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: list.isEmpty
                    ? _buildEmptyState()
                    : Column(
                        key: const ValueKey('triage-content'),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // 上半区：当前待分类卡片
                          Expanded(
                            flex: 5,
                            child: _buildActiveCard(
                              list[_skipOffset % list.length],
                              list.length,
                            ),
                          ),
                          const SizedBox(height: 12),
                          // 下半区：莫奈分类色块网格
                          Expanded(
                            flex: 5,
                            child: categories.isEmpty
                                ? Center(
                                    child: OutlinedButton.icon(
                                      onPressed: () => showCategoryManagerSheet(
                                        context,
                                        widget.controller,
                                      ),
                                      icon: const Icon(Icons.add),
                                      label: const Text('新建分类'),
                                    ),
                                  )
                                : GridView.builder(
                                    itemCount: categories.length,
                                    gridDelegate:
                                        const SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount: 2,
                                          mainAxisSpacing: 10,
                                          crossAxisSpacing: 10,
                                          mainAxisExtent: 72,
                                        ),
                                    itemBuilder: (ctx, idx) {
                                      final cat = categories[idx];
                                      final sw = cat.swatch;
                                      final count = counts[cat.id] ?? 0;
                                      final activeItem =
                                          list[_skipOffset % list.length];
                                      return ScaleTap(
                                        onTap: () => _classifyCurrent(
                                          activeItem,
                                          cat,
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 10,
                                          ),
                                          decoration: BoxDecoration(
                                            color: sw.background,
                                            borderRadius: BorderRadius.circular(
                                              15,
                                            ),
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(
                                                cat.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 14.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: sw.foreground,
                                                ),
                                              ),
                                              Text(
                                                '$count 条',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: sw.foreground
                                                      .withValues(alpha: 0.72),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveCard(MemoItem item, int totalCount) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 240),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) {
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.06),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        );
      },
      child: AnimatedScale(
        key: ValueKey(item.id),
        scale: _tintingOut ? 0.95 : 1.0,
        duration: const Duration(milliseconds: 170),
        curve: Curves.easeOutCubic,
        child: AnimatedOpacity(
          opacity: _tintingOut ? 0.35 : 1.0,
          duration: const Duration(milliseconds: 170),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 170),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.fromLTRB(18, 12, 14, 16),
            decoration: BoxDecoration(
              color: _tintingColor ?? MonetPalette.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: MonetPalette.divider),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        TimeFormat.relative(item.createdAt),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: MonetPalette.inkMuted,
                        ),
                      ),
                    ),
                    if (totalCount > 1)
                      TextButton(
                        onPressed: () {
                          setState(() => _skipOffset = _skipOffset + 1);
                        },
                        style: TextButton.styleFrom(
                          foregroundColor: MonetPalette.inkMuted,
                          visualDensity: VisualDensity.compact,
                        ),
                        child: const Text('下一张', style: TextStyle(fontSize: 12)),
                      ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: '编辑',
                      onPressed: () => _editMemoSheet(item),
                      icon: const Icon(
                        Icons.edit_outlined,
                        size: 18,
                        color: MonetPalette.inkMuted,
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: '删除',
                      onPressed: () => widget.controller.removeMemo(item.id),
                      icon: const Icon(
                        Icons.delete_outline,
                        size: 18,
                        color: MonetPalette.inkMuted,
                      ),
                    ),
                  ],
                ),
                const Divider(height: 10),
                Expanded(
                  child: SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4, right: 4),
                      child: Text(
                        item.content,
                        style: const TextStyle(
                          fontSize: 16.5,
                          height: 1.6,
                          color: MonetPalette.ink,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      key: const ValueKey('triage-empty'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: MonetPalette.surfaceWarm,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.check_rounded,
              color: MonetPalette.inkMuted,
              size: 26,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            '暂无未分类内容',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: MonetPalette.inkMuted,
            ),
          ),
        ],
      ),
    );
  }
}
