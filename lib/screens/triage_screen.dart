import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/memo_models.dart';
import '../state/memo_controller.dart';
import '../theme/monet_theme.dart';
import '../widgets/category_manager_sheet.dart';
import '../widgets/motion_widgets.dart';
import '../widgets/swipe_triage_deck.dart';

/// 记录最近一次可撤回动作（兼容撤回「向下投递分类」与撤回「上划删除」）
sealed class _UndoRecord {
  const _UndoRecord();
}

class _UndoClassify extends _UndoRecord {
  final String memoId;
  const _UndoClassify(this.memoId);
}

class _UndoDelete extends _UndoRecord {
  final MemoItem deletedItem;
  const _UndoDelete(this.deletedItem);
}

/// 第二页：「未分类」（74% 超大三层叠卡 + 底部紧凑 3 列莫奈投递坞）
class TriageScreen extends StatefulWidget {
  final MemoController controller;

  const TriageScreen({super.key, required this.controller});

  @override
  State<TriageScreen> createState() => _TriageScreenState();
}

class _TriageScreenState extends State<TriageScreen> {
  final SwipeTriageDeckController _deckController = SwipeTriageDeckController();
  final Map<String, GlobalKey> _bucketKeys = {};

  int _skipOffset = 0;
  _UndoRecord? _lastUndo;
  String? _hoveredCategoryId;
  String? _swallowedCategoryId;

  GlobalKey _keyForCategory(String categoryId) {
    return _bucketKeys.putIfAbsent(categoryId, GlobalKey.new);
  }

  /// 严格基于指尖真实屏幕坐标与各色块边界做精确命中（外扩仅 2px，不跨行串扰）
  MemoCategory? _hitTestBucket(Offset fingerGlobalPoint) {
    for (final cat in widget.controller.categories) {
      final ctx = _bucketKeys[cat.id]?.currentContext;
      if (ctx == null) continue;
      final box = ctx.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize || !box.attached) continue;
      final rect = (box.localToGlobal(Offset.zero) & box.size).inflate(2.0);
      if (rect.contains(fingerGlobalPoint)) {
        return cat;
      }
    }
    return null;
  }

  Offset? _bucketCenterOf(String categoryId) {
    final ctx = _bucketKeys[categoryId]?.currentContext;
    if (ctx == null) return null;
    final box = ctx.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || !box.attached) return null;
    return box.localToGlobal(box.size.center(Offset.zero));
  }

  List<MemoItem> _buildOrderedDeck(List<MemoItem> raw) {
    if (raw.isEmpty) return const [];
    final shift = _skipOffset % raw.length;
    if (shift == 0) return raw;
    return [...raw.sublist(shift), ...raw.sublist(0, shift)];
  }

  Future<void> _commitClassification(MemoItem item, MemoCategory cat) async {
    await widget.controller.classifyMemo(item.id, cat.id);
    if (!mounted) return;
    setState(() {
      _hoveredCategoryId = null;
      _skipOffset = 0;
      _lastUndo = _UndoClassify(item.id);
      _swallowedCategoryId = cat.id;
    });
    Future<void>.delayed(const Duration(milliseconds: 240), () {
      if (mounted && _swallowedCategoryId == cat.id) {
        setState(() => _swallowedCategoryId = null);
      }
    });
  }

  Future<void> _commitDeletion(MemoItem item) async {
    await widget.controller.removeMemo(item.id);
    if (!mounted) return;
    setState(() {
      _hoveredCategoryId = null;
      _skipOffset = 0;
      _lastUndo = _UndoDelete(item);
    });
  }

  Future<void> _undoLast() async {
    final record = _lastUndo;
    if (record == null) return;
    HapticFeedback.lightImpact();

    final bool fromTop;
    switch (record) {
      case _UndoClassify(:final memoId):
        fromTop = false;
        await widget.controller.classifyMemo(memoId, null);
      case _UndoDelete(:final deletedItem):
        fromTop = true;
        await widget.controller.restoreDeletedMemo(deletedItem);
    }

    if (!mounted) return;
    setState(() {
      _lastUndo = null;
      _skipOffset = 0;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _deckController.playUndoEntrance(fromTop: fromTop);
    });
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
                maxLines: 9,
                minLines: 3,
                style: const TextStyle(fontSize: 15.5, height: 1.55),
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

  /// 根据分类数量自适应底部紧凑投递坞高度，把最大纵向空间留给上方大卡片
  double _computeDockHeight(int categoryCount) {
    if (categoryCount == 0) return 56.0;
    final rows = ((categoryCount - 1) ~/ 3) + 1;
    final visibleRows = math.min(rows, 2);
    final baseHeight = visibleRows * 50.0 + (visibleRows - 1) * 8.0;
    // 超过 6 个分类时多露 14dp 提示可轻微上下滚动
    return rows > 2 ? baseHeight + 14.0 : baseHeight;
  }

  @override
  Widget build(BuildContext context) {
    final rawList = widget.controller.uncategorizedMemos;
    final deck = _buildOrderedDeck(rawList);
    final categories = widget.controller.categories;
    final counts = widget.controller.categoryCounts;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 顶栏（支持撤回分类与撤回上划删除）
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
                if (deck.isNotEmpty)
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
                        '${deck.length} 条',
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
                  child: _lastUndo != null
                      ? TextButton.icon(
                          key: ValueKey(_lastUndo.hashCode),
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
                child: deck.isEmpty
                    ? _buildEmptyState()
                    : Column(
                        key: const ValueKey('large-swipe-triage'),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // 上半主视觉（占满除底部紧凑色块坞外的所有纵向空间 ≈ 74%）
                          Expanded(
                            child: SwipeTriageDeck(
                              items: deck,
                              deckController: _deckController,
                              hitTestBucket: _hitTestBucket,
                              bucketCenterOf: _bucketCenterOf,
                              onHoverCategoryChanged: (catId) {
                                if (_hoveredCategoryId != catId) {
                                  setState(() => _hoveredCategoryId = catId);
                                }
                              },
                              onClassified: _commitClassification,
                              onDeleted: _commitDeletion,
                              onNextCard: () {
                                setState(() => _skipOffset = _skipOffset + 1);
                              },
                              onEdit: _editMemoSheet,
                            ),
                          ),
                          const SizedBox(height: 10),

                          // 底部紧凑 3 列莫奈色块投递坞
                          SizedBox(
                            height: _computeDockHeight(categories.length),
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
                                    padding: EdgeInsets.zero,
                                    physics: categories.length <= 6
                                        ? const NeverScrollableScrollPhysics()
                                        : const BouncingScrollPhysics(),
                                    itemCount: categories.length,
                                    gridDelegate:
                                        const SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount: 3,
                                          mainAxisSpacing: 8,
                                          crossAxisSpacing: 8,
                                          mainAxisExtent: 50,
                                        ),
                                    itemBuilder: (ctx, idx) {
                                      final cat = categories[idx];
                                      final sw = cat.swatch;
                                      final count = counts[cat.id] ?? 0;
                                      final isHovered =
                                          _hoveredCategoryId == cat.id;
                                      final isSwallowing =
                                          _swallowedCategoryId == cat.id;
                                      final targetScale = isSwallowing
                                          ? 1.07
                                          : (isHovered ? 1.055 : 1.0);

                                      return KeyedSubtree(
                                        key: _keyForCategory(cat.id),
                                        child: ScaleTap(
                                          onTap: () => _deckController
                                              .flyToCategory(cat),
                                          child: AnimatedScale(
                                            scale: targetScale,
                                            duration: const Duration(
                                              milliseconds: 180,
                                            ),
                                            curve: Curves.easeOutBack,
                                            child: AnimatedContainer(
                                              duration: const Duration(
                                                milliseconds: 130,
                                              ),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 8,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: sw.background,
                                                borderRadius:
                                                    BorderRadius.circular(14),
                                                border: Border.all(
                                                  color: isHovered
                                                      ? MonetPalette.ink
                                                      : Colors.transparent,
                                                  width: 1.8,
                                                ),
                                              ),
                                              child: Row(
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      cat.name,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 13.5,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: sw.foreground,
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 5.5,
                                                          vertical: 1.5,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: Colors.white
                                                          .withValues(
                                                            alpha: 0.45,
                                                          ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            999,
                                                          ),
                                                    ),
                                                    child: Text(
                                                      '$count',
                                                      style: TextStyle(
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: sw.foreground,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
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
