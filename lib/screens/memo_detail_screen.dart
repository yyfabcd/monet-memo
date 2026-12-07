import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/memo_models.dart';
import '../state/memo_controller.dart';
import '../theme/monet_theme.dart';
import '../utils/time_format.dart';
import '../widgets/motion_widgets.dart';

/// 笔记详情与「纵向追加进展」页面（纯方案 A：单卡内垂直生长，零连线负担）
class MemoDetailScreen extends StatefulWidget {
  final MemoController controller;
  final String memoId;

  const MemoDetailScreen({
    super.key,
    required this.controller,
    required this.memoId,
  });

  @override
  State<MemoDetailScreen> createState() => _MemoDetailScreenState();
}

class _MemoDetailScreenState extends State<MemoDetailScreen> {
  final TextEditingController _followupCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  bool _hasInput = false;

  @override
  void initState() {
    super.initState();
    _followupCtrl.addListener(() {
      final nonEmpty = _followupCtrl.text.trim().isNotEmpty;
      if (nonEmpty != _hasInput) {
        setState(() => _hasInput = nonEmpty);
      }
    });
  }

  @override
  void dispose() {
    _followupCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitFollowup() async {
    final text = _followupCtrl.text.trim();
    if (text.isEmpty) return;

    HapticFeedback.lightImpact();
    _followupCtrl.clear();
    FocusManager.instance.primaryFocus?.unfocus();
    await widget.controller.addFollowup(widget.memoId, text);

    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Future<void> _openEditMainSheet(MemoItem memo) async {
    final ctrl = TextEditingController(text: memo.content);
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
              '编辑笔记',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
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
                maxLines: 7,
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
                  await widget.controller.updateContent(memo.id, text);
                }
              },
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openEditFollowupSheet(MemoFollowup item) async {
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
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  '编辑进展',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                TextButton.icon(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await widget.controller.removeFollowup(item.id);
                  },
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 18,
                    color: MonetPalette.dangerFg,
                  ),
                  label: const Text(
                    '删除',
                    style: TextStyle(color: MonetPalette.dangerFg),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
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
                minLines: 2,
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
                  await widget.controller.editFollowup(item.id, text);
                }
              },
              child: const Text('保存'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openCategoryPicker(MemoItem memo) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                '选择分类',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final cat in widget.controller.categories)
                    ScaleTap(
                      onTap: () async {
                        Navigator.pop(ctx);
                        await widget.controller.classifyMemo(memo.id, cat.id);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: cat.swatch.background,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: memo.categoryId == cat.id
                                ? MonetPalette.ink
                                : Colors.transparent,
                            width: 1.6,
                          ),
                        ),
                        child: Text(
                          cat.name,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: cat.swatch.foreground,
                          ),
                        ),
                      ),
                    ),
                  if (memo.categoryId != null)
                    ScaleTap(
                      onTap: () async {
                        Navigator.pop(ctx);
                        await widget.controller.classifyMemo(memo.id, null);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: MonetPalette.surfaceWarm,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          '设为未分类',
                          style: TextStyle(
                            fontSize: 13.5,
                            color: MonetPalette.inkMuted,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final memo = widget.controller.memoById(widget.memoId);
        if (memo == null) {
          return const Scaffold(body: SizedBox.shrink());
        }

        final sw = widget.controller.swatchForMemo(memo);
        final catName = widget.controller.categoryNameOf(memo);
        final followups = widget.controller.followupsOf(memo.id);
        final lineColor = sw?.border ?? MonetPalette.divider;

        return Scaffold(
          appBar: AppBar(
            title: const Text('笔记详情'),
            actions: [
              IconButton(
                tooltip: '编辑',
                onPressed: () => _openEditMainSheet(memo),
                icon: const Icon(Icons.edit_outlined, size: 20),
              ),
              IconButton(
                tooltip: '删除',
                onPressed: () async {
                  final nav = Navigator.of(context);
                  await widget.controller.removeMemo(memo.id);
                  nav.pop();
                },
                icon: const Icon(Icons.delete_outline, size: 20),
              ),
            ],
          ),
          body: Column(
            children: [
              Expanded(
                child: ListView(
                  controller: _scrollCtrl,
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  children: [
                    // 1. 主笔记莫奈色块卡片（切换分类时平滑变色）
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.all(18),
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
                          Row(
                            children: [
                              ScaleTap(
                                onTap: () => _openCategoryPicker(memo),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: sw != null
                                        ? Colors.white.withValues(alpha: 0.6)
                                        : MonetPalette.surfaceWarm,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        catName,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color:
                                              sw?.foreground ??
                                              MonetPalette.ink,
                                        ),
                                      ),
                                      const SizedBox(width: 3),
                                      Icon(
                                        Icons.expand_more_rounded,
                                        size: 15,
                                        color:
                                            sw?.foreground ?? MonetPalette.ink,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  TimeFormat.relative(memo.createdAt),
                                  textAlign: TextAlign.right,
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
                            ],
                          ),
                          const SizedBox(height: 14),
                          Text(
                            memo.content,
                            style: TextStyle(
                              fontSize: 16.5,
                              height: 1.6,
                              color: sw?.foreground ?? MonetPalette.ink,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    // 2. 纵向追加进展时间线区域
                    Row(
                      children: [
                        const Text(
                          '追加进展',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: MonetPalette.ink,
                          ),
                        ),
                        if (followups.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          Text(
                            '(${followups.length})',
                            style: const TextStyle(
                              fontSize: 13,
                              color: MonetPalette.inkMuted,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 10),

                    if (followups.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        child: Text(
                          '暂无后续进展，可在底部继续补充想法',
                          style: const TextStyle(
                            fontSize: 13,
                            color: MonetPalette.inkHint,
                          ),
                        ),
                      )
                    else
                      for (var i = 0; i < followups.length; i++)
                        _buildTimelineItem(
                          item: followups[i],
                          isLast: i == followups.length - 1,
                          lineColor: lineColor,
                          dotColor: sw?.background ?? MonetPalette.surfaceWarm,
                        ),
                  ],
                ),
              ),

              // 3. 底部常驻「追加进展」输入条
              SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  decoration: const BoxDecoration(
                    color: MonetPalette.canvas,
                    border: Border(top: BorderSide(color: MonetPalette.divider)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: MonetPalette.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: MonetPalette.divider),
                          ),
                          child: TextField(
                            controller: _followupCtrl,
                            minLines: 1,
                            maxLines: 4,
                            style: const TextStyle(fontSize: 14.5),
                            decoration: const InputDecoration(
                              border: InputBorder.none,
                              hintText: '追加进展…',
                              hintStyle: TextStyle(
                                fontSize: 14,
                                color: MonetPalette.inkHint,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ScaleTap(
                        onTap: _hasInput ? _submitFollowup : null,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: _hasInput
                                ? MonetPalette.ink
                                : MonetPalette.surfaceWarm,
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Text(
                            '追加',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: _hasInput
                                  ? MonetPalette.canvas
                                  : MonetPalette.inkHint,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTimelineItem({
    required MemoFollowup item,
    required bool isLast,
    required Color lineColor,
    required Color dotColor,
  }) {
    return TweenAnimationBuilder<double>(
      key: ValueKey(item.id),
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, (1 - value) * 10),
            child: child,
          ),
        );
      },
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 左侧时间轴竖线与圆点
            SizedBox(
              width: 22,
              child: Column(
                children: [
                  const SizedBox(height: 6),
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: lineColor, width: 2),
                    ),
                  ),
                  if (!isLast)
                    Expanded(
                      child: Container(width: 1.5, color: lineColor),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            // 右侧进展内容卡
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: ScaleTap(
                  pressedScale: 0.985,
                  onTap: () => _openEditFollowupSheet(item),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(14, 11, 12, 12),
                    decoration: BoxDecoration(
                      color: MonetPalette.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: MonetPalette.divider),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                TimeFormat.relative(item.createdAt),
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: MonetPalette.inkMuted,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.more_horiz_rounded,
                              size: 16,
                              color: MonetPalette.inkHint,
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          item.content,
                          style: const TextStyle(
                            fontSize: 14.5,
                            height: 1.55,
                            color: MonetPalette.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
