import 'package:flutter/material.dart';

import '../models/memo_models.dart';
import '../state/memo_controller.dart';
import '../theme/monet_theme.dart';
import '../utils/time_format.dart';
import '../widgets/category_manager_sheet.dart';
import '../widgets/motion_widgets.dart';
import 'memo_detail_screen.dart';

/// 第三页：「全部」（纯方案 A：莫奈色块卡片流 + 顶部色块筛选 + 点开纵向追加进展）
class LibraryScreen extends StatefulWidget {
  final MemoController controller;
  final VoidCallback onOpenSettings;

  const LibraryScreen({
    super.key,
    required this.controller,
    required this.onOpenSettings,
  });

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openDetail(MemoItem item) {
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).push(
      buildSmoothRoute<void>(
        MemoDetailScreen(controller: widget.controller, memoId: item.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final categories = widget.controller.categories;
    final selectedCatId = widget.controller.selectedCategoryId;
    final memos = widget.controller.visibleMemos;
    final counts = widget.controller.categoryCounts;
    final totalCount = widget.controller.allMemos.length;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 顶栏
            Row(
              children: [
                const Text(
                  '全部',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: MonetPalette.ink,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$totalCount 条',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: MonetPalette.inkMuted,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '管理分类',
                  onPressed: () =>
                      showCategoryManagerSheet(context, widget.controller),
                  icon: const Icon(
                    Icons.folder_outlined,
                    size: 20,
                    color: MonetPalette.ink,
                  ),
                ),
                IconButton(
                  tooltip: '设置',
                  onPressed: widget.onOpenSettings,
                  icon: const Icon(
                    Icons.settings_outlined,
                    size: 20,
                    color: MonetPalette.inkMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),

            // 搜索栏
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: MonetPalette.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: MonetPalette.divider),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.search_rounded,
                    size: 18,
                    color: MonetPalette.inkMuted,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: widget.controller.setSearchQuery,
                      style: const TextStyle(fontSize: 14),
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        hintText: '搜索…',
                        hintStyle: TextStyle(
                          fontSize: 14,
                          color: MonetPalette.inkHint,
                        ),
                      ),
                    ),
                  ),
                  if (widget.controller.searchQuery.isNotEmpty)
                    GestureDetector(
                      onTap: () {
                        _searchCtrl.clear();
                        widget.controller.setSearchQuery('');
                      },
                      child: const Icon(
                        Icons.close_rounded,
                        size: 17,
                        color: MonetPalette.inkMuted,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // 顶部莫奈色块筛选条
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _buildFilterChip(
                    label: '全部 ($totalCount)',
                    selected: selectedCatId == null,
                    bg: MonetPalette.ink,
                    fg: MonetPalette.canvas,
                    unselectedBg: MonetPalette.surfaceWarm,
                    unselectedFg: MonetPalette.ink,
                    onTap: () => widget.controller.setCategoryFilter(null),
                  ),
                  for (final cat in categories)
                    _buildFilterChip(
                      label: '${cat.name} (${counts[cat.id] ?? 0})',
                      selected: selectedCatId == cat.id,
                      bg: cat.swatch.background,
                      fg: cat.swatch.foreground,
                      unselectedBg: cat.swatch.background.withValues(
                        alpha: 0.58,
                      ),
                      unselectedFg: cat.swatch.foreground,
                      showBorderOnSelect: true,
                      onTap: () => widget.controller.setCategoryFilter(
                        selectedCatId == cat.id ? null : cat.id,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // 莫奈色块卡片流（切换分类或搜索时带平滑淡入过渡）
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: memos.isEmpty
                    ? _buildEmptyState()
                    : ListView.separated(
                        key: ValueKey(
                          '${selectedCatId ?? "all"}_${widget.controller.searchQuery}',
                        ),
                        padding: const EdgeInsets.only(bottom: 16),
                        itemCount: memos.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (ctx, i) {
                          final item = memos[i];
                          final sw = widget.controller.swatchForMemo(item);
                          final catName = widget.controller.categoryNameOf(
                            item,
                          );
                          final followups = widget.controller.followupsOf(
                            item.id,
                          );

                          return ScaleTap(
                            pressedScale: 0.98,
                            onTap: () => _openDetail(item),
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: sw?.background ?? MonetPalette.surface,
                                borderRadius: BorderRadius.circular(18),
                                border: sw == null
                                    ? Border.all(color: MonetPalette.divider)
                                    : null,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.content,
                                    maxLines: 4,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 15,
                                      height: 1.55,
                                      color: sw?.foreground ?? MonetPalette.ink,
                                    ),
                                  ),
                                  if (followups.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: sw != null
                                            ? Colors.white.withValues(
                                                alpha: 0.45,
                                              )
                                            : MonetPalette.surfaceWarm,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              '最新进展：${followups.last.content.replaceAll('\n', ' ')}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 12,
                                                color:
                                                    (sw?.foreground ??
                                                            MonetPalette.ink)
                                                        .withValues(
                                                          alpha: 0.85,
                                                        ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: sw != null
                                              ? Colors.white.withValues(
                                                  alpha: 0.55,
                                                )
                                              : MonetPalette.surfaceWarm,
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: Text(
                                          catName,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color:
                                                sw?.foreground ??
                                                MonetPalette.inkMuted,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          TimeFormat.relative(item.createdAt),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color:
                                                (sw?.foreground ??
                                                        MonetPalette.inkMuted)
                                                    .withValues(alpha: 0.72),
                                          ),
                                        ),
                                      ),
                                      if (followups.isNotEmpty)
                                        Text(
                                          '追加 ${followups.length} 条 ▸',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color:
                                                sw?.foreground ??
                                                MonetPalette.ink,
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip({
    required String label,
    required bool selected,
    required Color bg,
    required Color fg,
    required Color unselectedBg,
    required Color unselectedFg,
    required VoidCallback onTap,
    bool showBorderOnSelect = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ScaleTap(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? bg : unselectedBg,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: selected && showBorderOnSelect
                  ? MonetPalette.ink
                  : Colors.transparent,
              width: 1.5,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? fg : unselectedFg,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      key: const ValueKey('lib-empty'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.notes_rounded,
            size: 34,
            color: MonetPalette.inkHint,
          ),
          const SizedBox(height: 10),
          Text(
            widget.controller.searchQuery.isNotEmpty ? '未找到匹配内容' : '暂无笔记',
            style: const TextStyle(fontSize: 14.5, color: MonetPalette.inkMuted),
          ),
        ],
      ),
    );
  }
}
