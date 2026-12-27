import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../models/memo_models.dart';
import '../theme/monet_theme.dart';
import '../utils/time_format.dart';

/// 外部触发滑卡飞入或方向性撤回入场动画的控制器
class SwipeTriageDeckController {
  _SwipeTriageDeckState? _state;

  void _attach(_SwipeTriageDeckState state) => _state = state;
  void _detach(_SwipeTriageDeckState state) {
    if (_state == state) _state = null;
  }

  /// 直接点击底部某个莫奈分类色块时，驱动顶层大卡片飞入该色块
  Future<void> flyToCategory(MemoCategory category) async {
    await _state?._triggerFlyToCategory(category);
  }

  /// 点击「撤回」后播放逆向归位动画（[fromTop] 为 true 表示从上方找回刚删除的卡片）
  void playUndoEntrance({required bool fromTop}) {
    _state?._triggerUndoEntrance(fromTop: fromTop);
  }
}

enum _DeckAnimMode {
  none,
  springBack,
  flyToBucket,
  flyUpDelete,
  flySideNext,
  undoEnter,
}

enum _ActiveZone { neutral, bucket, deleteUp, nextLeft, nextRight }

/// 大比例三层纯扁平叠卡组件：
/// - ↑ 上划删除
/// - ← / → 左右划切换下一张
/// - ↓ 向下拖入莫奈色块（卡片随下移向指尖锚点微缩，配合纯指尖真实坐标精准命中）
class SwipeTriageDeck extends StatefulWidget {
  final List<MemoItem> items;
  final SwipeTriageDeckController deckController;
  final MemoCategory? Function(Offset fingerGlobalPoint) hitTestBucket;
  final Offset? Function(String categoryId) bucketCenterOf;
  final ValueChanged<String?> onHoverCategoryChanged;
  final Future<void> Function(MemoItem item, MemoCategory category)
  onClassified;
  final Future<void> Function(MemoItem item) onDeleted;
  final VoidCallback onNextCard;
  final ValueChanged<MemoItem> onEdit;

  const SwipeTriageDeck({
    super.key,
    required this.items,
    required this.deckController,
    required this.hitTestBucket,
    required this.bucketCenterOf,
    required this.onHoverCategoryChanged,
    required this.onClassified,
    required this.onDeleted,
    required this.onNextCard,
    required this.onEdit,
  });

  @override
  State<SwipeTriageDeck> createState() => _SwipeTriageDeckState();
}

class _SwipeTriageDeckState extends State<SwipeTriageDeck>
    with SingleTickerProviderStateMixin {
  static const double _deleteThresholdDy = -64.0;
  static const double _nextThresholdDx = 60.0;

  final GlobalKey _topCardKey = GlobalKey();
  late final AnimationController _animController;

  bool _isDragging = false;
  Alignment _grabAlignment = Alignment.center;
  Offset _dragOffset = Offset.zero;

  Offset _animStartOffset = Offset.zero;
  Offset _animEndOffset = Offset.zero;
  double _animStartScale = 1.0;
  _DeckAnimMode _animMode = _DeckAnimMode.none;

  MemoCategory? _hoveredCategory;
  MemoCategory? _targetCategory;
  _ActiveZone _lastHapticZone = _ActiveZone.neutral;

  @override
  void initState() {
    super.initState();
    widget.deckController._attach(this);
    _animController = AnimationController.unbounded(vsync: this)
      ..addListener(() {
        if (mounted) setState(() {});
      });
  }

  @override
  void didUpdateWidget(covariant SwipeTriageDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.deckController != widget.deckController) {
      oldWidget.deckController._detach(this);
      widget.deckController._attach(this);
    }
  }

  @override
  void dispose() {
    widget.deckController._detach(this);
    _animController.dispose();
    super.dispose();
  }

  bool get _isCommitting =>
      _animMode == _DeckAnimMode.flyToBucket ||
      _animMode == _DeckAnimMode.flyUpDelete ||
      _animMode == _DeckAnimMode.flySideNext;

  RenderBox? _topCardBox() {
    final ctx = _topCardKey.currentContext;
    if (ctx == null) return null;
    final box = ctx.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || !box.attached) return null;
    return box;
  }

  /// 向下拖动时卡片围绕手指抓取点适度微缩（1.0 -> 0.72），让下方两排色块清晰可见
  double _liveDragScale(Offset offset) {
    if (offset.dy <= 14.0) return 1.0;
    final t = ((offset.dy - 14.0) / 170.0).clamp(0.0, 1.0);
    return lerpDouble(1.0, 0.72, t)!;
  }

  _ActiveZone _computeZone(Offset offset, MemoCategory? hitBucket) {
    if (hitBucket != null) return _ActiveZone.bucket;
    if (offset.dy < _deleteThresholdDy &&
        offset.dy.abs() > offset.dx.abs() * 1.05) {
      return _ActiveZone.deleteUp;
    }
    if (widget.items.length > 1 &&
        offset.dx.abs() > _nextThresholdDx &&
        offset.dx.abs() >= offset.dy.abs()) {
      return offset.dx < 0 ? _ActiveZone.nextLeft : _ActiveZone.nextRight;
    }
    return _ActiveZone.neutral;
  }

  void _updateHoverAndHaptics(Offset offset, MemoCategory? hitBucket) {
    final bucketChanged = _hoveredCategory?.id != hitBucket?.id;
    if (bucketChanged) {
      _hoveredCategory = hitBucket;
      widget.onHoverCategoryChanged(hitBucket?.id);
      if (hitBucket != null) {
        HapticFeedback.selectionClick();
      }
    }

    final zone = _computeZone(offset, hitBucket);
    if (zone != _lastHapticZone) {
      if (zone == _ActiveZone.deleteUp) {
        HapticFeedback.mediumImpact();
      } else if (zone == _ActiveZone.nextLeft ||
          zone == _ActiveZone.nextRight) {
        HapticFeedback.selectionClick();
      }
      _lastHapticZone = zone;
    }
  }

  void _onPanStart(DragStartDetails details) {
    if (_isCommitting || widget.items.isEmpty) return;
    if (_animController.isAnimating) {
      _animController.stop();
    }

    // 记录手指在卡片上的相对抓取锚点，确保向下微缩时指尖位置不漂移
    Alignment grab = Alignment.center;
    final box = _topCardBox();
    if (box != null && box.size.width > 0 && box.size.height > 0) {
      final nx = ((details.localPosition.dx / box.size.width) * 2.0 - 1.0)
          .clamp(-0.9, 0.9);
      final ny = ((details.localPosition.dy / box.size.height) * 2.0 - 1.0)
          .clamp(-0.9, 0.9);
      grab = Alignment(nx, ny);
    }

    setState(() {
      _isDragging = true;
      _grabAlignment = grab;
      _animMode = _DeckAnimMode.none;
      _lastHapticZone = _ActiveZone.neutral;
    });
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_isCommitting || widget.items.isEmpty) return;

    Offset delta = details.delta;
    // 仅剩 1 张卡片时，纯水平拖动给予柔和阻尼感提示不可切下一张
    if (widget.items.length == 1 &&
        (_dragOffset.dy.abs() < 36) &&
        details.delta.dx.abs() > details.delta.dy.abs()) {
      delta = Offset(details.delta.dx * 0.48, details.delta.dy);
    }

    final nextOffset = _dragOffset + delta;

    // 严格以手指真实全局坐标检测底部莫奈色块，彻底杜绝上下排误判
    final MemoCategory? hit = widget.hitTestBucket(details.globalPosition);
    _updateHoverAndHaptics(nextOffset, hit);

    setState(() {
      _dragOffset = nextOffset;
    });
  }

  Future<void> _onPanEnd(DragEndDetails details) async {
    if (_isCommitting || widget.items.isEmpty) return;
    _isDragging = false;

    // 1. 优先响应已磁吸命中的底部莫奈分类色块
    final hit = _hoveredCategory;
    if (hit != null) {
      final currentScale = _liveDragScale(_dragOffset);
      _hoveredCategory = null;
      widget.onHoverCategoryChanged(null);
      await _triggerFlyToCategory(hit, startScale: currentScale);
      return;
    }

    final v = details.velocity.pixelsPerSecond;

    // 2. 上划删除判定（位移达标或向上快速轻甩）
    final isUpDelete =
        (_dragOffset.dy < _deleteThresholdDy &&
            _dragOffset.dy.abs() > _dragOffset.dx.abs() * 1.05) ||
        (_dragOffset.dy < -26 && v.dy < -720 && v.dy.abs() > v.dx.abs());
    if (isUpDelete) {
      await _triggerFlyUpDelete();
      return;
    }

    // 3. 左右划切换下一张判定（位移达标或水平快速轻甩）
    final canNext = widget.items.length > 1;
    final isSideNext =
        canNext &&
        ((_dragOffset.dx.abs() > _nextThresholdDx &&
                _dragOffset.dx.abs() >= _dragOffset.dy.abs()) ||
            (_dragOffset.dx.abs() > 24 &&
                v.dx.abs() > 700 &&
                v.dx.abs() > v.dy.abs()));
    if (isSideNext) {
      final goLeft = _dragOffset.dx != 0 ? _dragOffset.dx < 0 : v.dx < 0;
      await _triggerFlySideNext(goLeft: goLeft);
      return;
    }

    // 4. 未达任何动作阈值：真实物理阻尼弹簧回弹归位
    _triggerSpringBack();
  }

  void _onPanCancel() {
    if (_isCommitting) return;
    _isDragging = false;
    _hoveredCategory = null;
    widget.onHoverCategoryChanged(null);
    _triggerSpringBack();
  }

  Future<void> _runTimedAnim(Duration duration) async {
    await _animController.animateTo(
      1.0,
      duration: duration,
      curve: Curves.linear,
    );
  }

  void _triggerSpringBack() {
    _animStartOffset = _dragOffset;
    _animStartScale = _liveDragScale(_dragOffset);
    _animEndOffset = Offset.zero;
    _animMode = _DeckAnimMode.springBack;
    _animController.value = 0.0;

    const spring = SpringDescription(mass: 1.0, stiffness: 460.0, damping: 30.0);
    final sim = SpringSimulation(spring, 0.0, 1.0, 0.0);
    _animController.animateWith(sim).then((_) {
      if (!mounted) return;
      if (_animMode == _DeckAnimMode.springBack) {
        setState(() {
          _animMode = _DeckAnimMode.none;
          _dragOffset = Offset.zero;
          _grabAlignment = Alignment.center;
        });
      }
    });
  }

  Future<void> _triggerFlyToCategory(
    MemoCategory category, {
    double startScale = 1.0,
  }) async {
    if (_isCommitting || widget.items.isEmpty) return;
    final activeItem = widget.items.first;
    HapticFeedback.lightImpact();

    final box = _topCardBox();
    final cardCenter = box?.localToGlobal(box.size.center(Offset.zero));
    final bucketCenter = widget.bucketCenterOf(category.id);

    Offset targetDelta = Offset(_dragOffset.dx, _dragOffset.dy + 160);
    if (cardCenter != null && bucketCenter != null) {
      targetDelta = bucketCenter - cardCenter;
    }

    setState(() {
      _isDragging = false;
      _targetCategory = category;
      _animStartOffset = _dragOffset;
      _animStartScale = startScale;
      _animEndOffset = targetDelta;
      _animMode = _DeckAnimMode.flyToBucket;
      _animController.value = 0.0;
    });

    await _runTimedAnim(const Duration(milliseconds: 205));
    if (!mounted) return;

    await widget.onClassified(activeItem, category);
    if (!mounted) return;
    setState(() {
      _animMode = _DeckAnimMode.none;
      _dragOffset = Offset.zero;
      _targetCategory = null;
      _grabAlignment = Alignment.center;
    });
  }

  Future<void> _triggerFlyUpDelete() async {
    if (_isCommitting || widget.items.isEmpty) return;
    final activeItem = widget.items.first;
    HapticFeedback.lightImpact();

    setState(() {
      _isDragging = false;
      _animStartOffset = _dragOffset;
      _animStartScale = _liveDragScale(_dragOffset);
      _animEndOffset = Offset(_dragOffset.dx * 0.4, -310);
      _animMode = _DeckAnimMode.flyUpDelete;
      _animController.value = 0.0;
    });

    await _runTimedAnim(const Duration(milliseconds: 195));
    if (!mounted) return;

    await widget.onDeleted(activeItem);
    if (!mounted) return;
    setState(() {
      _animMode = _DeckAnimMode.none;
      _dragOffset = Offset.zero;
      _grabAlignment = Alignment.center;
    });
  }

  Future<void> _triggerFlySideNext({required bool goLeft}) async {
    if (_isCommitting || widget.items.length <= 1) return;

    setState(() {
      _isDragging = false;
      _animStartOffset = _dragOffset;
      _animStartScale = _liveDragScale(_dragOffset);
      _animEndOffset = Offset(goLeft ? -390.0 : 390.0, _dragOffset.dy * 0.35);
      _animMode = _DeckAnimMode.flySideNext;
      _animController.value = 0.0;
    });

    await _runTimedAnim(const Duration(milliseconds: 205));
    if (!mounted) return;

    widget.onNextCard();
    setState(() {
      _animMode = _DeckAnimMode.none;
      _dragOffset = Offset.zero;
      _grabAlignment = Alignment.center;
    });
  }

  void _triggerUndoEntrance({required bool fromTop}) {
    if (_isCommitting) return;
    setState(() {
      _animStartOffset = Offset(0, fromTop ? -76.0 : 68.0);
      _animEndOffset = Offset.zero;
      _animStartScale = 0.90;
      _animMode = _DeckAnimMode.undoEnter;
      _animController.value = 0.0;
    });
    _runTimedAnim(const Duration(milliseconds: 230)).then((_) {
      if (!mounted) return;
      if (_animMode == _DeckAnimMode.undoEnter) {
        setState(() {
          _animMode = _DeckAnimMode.none;
          _dragOffset = Offset.zero;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) {
      return const SizedBox.shrink();
    }

    Offset currentOffset = _dragOffset;
    double topScale = _liveDragScale(_dragOffset);
    double topOpacity = 1.0;
    Alignment scaleAlign = _grabAlignment;
    double backLiftProgress = (_dragOffset.distance / 125.0).clamp(0.0, 1.0);

    final rawT = _animController.value;
    switch (_animMode) {
      case _DeckAnimMode.none:
        break;
      case _DeckAnimMode.springBack:
        currentOffset = Offset.lerp(_animStartOffset, _animEndOffset, rawT)!;
        topScale = lerpDouble(_animStartScale, 1.0, rawT.clamp(0.0, 1.0))!;
        backLiftProgress = (currentOffset.distance / 125.0).clamp(0.0, 1.0);
      case _DeckAnimMode.flyToBucket:
        final t = Curves.easeInCubic.transform(rawT.clamp(0.0, 1.0));
        scaleAlign = Alignment.center;
        currentOffset = Offset.lerp(_animStartOffset, _animEndOffset, t)!;
        topScale = lerpDouble(_animStartScale, 0.22, t)!;
        topOpacity = (1.0 - t * 1.06).clamp(0.0, 1.0);
        backLiftProgress = Curves.easeOutCubic.transform(rawT.clamp(0.0, 1.0));
      case _DeckAnimMode.flyUpDelete:
        final t = Curves.easeInCubic.transform(rawT.clamp(0.0, 1.0));
        scaleAlign = Alignment.center;
        currentOffset = Offset.lerp(_animStartOffset, _animEndOffset, t)!;
        topScale = lerpDouble(_animStartScale, 0.80, t)!;
        topOpacity = (1.0 - t).clamp(0.0, 1.0);
        backLiftProgress = Curves.easeOutCubic.transform(rawT.clamp(0.0, 1.0));
      case _DeckAnimMode.flySideNext:
        final t = Curves.easeOutCubic.transform(rawT.clamp(0.0, 1.0));
        scaleAlign = Alignment.center;
        currentOffset = Offset.lerp(_animStartOffset, _animEndOffset, t)!;
        topScale = lerpDouble(_animStartScale, 0.94, t)!;
        topOpacity = (1.0 - t).clamp(0.0, 1.0);
        backLiftProgress = t;
      case _DeckAnimMode.undoEnter:
        final t = Curves.easeOutCubic.transform(rawT.clamp(0.0, 1.0));
        scaleAlign = Alignment.center;
        currentOffset = Offset.lerp(_animStartOffset, _animEndOffset, t)!;
        topScale = lerpDouble(_animStartScale, 1.0, t)!;
        topOpacity = t;
        backLiftProgress = 1.0 - t;
    }

    final rotation = (currentOffset.dx / 380.0).clamp(-0.15, 0.15);
    final activeCategory = _targetCategory ?? _hoveredCategory;
    final zone = _animMode == _DeckAnimMode.flyUpDelete
        ? _ActiveZone.deleteUp
        : (activeCategory != null
              ? _ActiveZone.bucket
              : (_isDragging
                    ? _computeZone(currentOffset, null)
                    : _ActiveZone.neutral));

    final layer2Scale = lerpDouble(0.955, 1.0, backLiftProgress)!;
    final layer2Dy = lerpDouble(10.0, 0.0, backLiftProgress)!;
    final layer3Scale = lerpDouble(0.91, 0.955, backLiftProgress)!;
    final layer3Dy = lerpDouble(19.0, 10.0, backLiftProgress)!;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // 第 3 层底层卡片露边
        if (widget.items.length >= 3)
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            bottom: 20,
            child: Transform.translate(
              offset: Offset(0, layer3Dy),
              child: Transform.scale(
                scale: layer3Scale,
                alignment: Alignment.bottomCenter,
                child: _buildBackCard(
                  memo: widget.items[2],
                  bgColor: const Color(0xFFF1EEE6),
                ),
              ),
            ),
          ),

        // 第 2 层预备卡片（随顶层滑动实时放大上浮）
        if (widget.items.length >= 2)
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            bottom: 20,
            child: Transform.translate(
              offset: Offset(0, layer2Dy),
              child: Transform.scale(
                scale: layer2Scale,
                alignment: Alignment.bottomCenter,
                child: _buildBackCard(
                  memo: widget.items[1],
                  bgColor: const Color(0xFFFAF8F3),
                ),
              ),
            ),
          ),

        // 第 1 层超大可交互主卡
        Positioned(
          key: _topCardKey,
          left: 0,
          right: 0,
          top: 0,
          bottom: 20,
          child: Transform.translate(
            offset: currentOffset,
            child: Transform.rotate(
              angle: rotation,
              child: Transform.scale(
                scale: topScale,
                alignment: scaleAlign,
                child: Opacity(
                  opacity: topOpacity,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => widget.onEdit(widget.items.first),
                    onPanStart: _onPanStart,
                    onPanUpdate: _onPanUpdate,
                    onPanEnd: _onPanEnd,
                    onPanCancel: _onPanCancel,
                    child: _buildLargeFrontCard(
                      item: widget.items.first,
                      totalCount: widget.items.length,
                      zone: zone,
                      activeCategory: activeCategory,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBackCard({required MemoItem memo, required Color bgColor}) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: MonetPalette.divider),
      ),
      child: Align(
        alignment: Alignment.topLeft,
        child: Padding(
          padding: const EdgeInsets.only(top: 34),
          child: Text(
            memo.content,
            maxLines: 5,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16.5,
              height: 1.6,
              color: MonetPalette.ink.withValues(alpha: 0.38),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLargeFrontCard({
    required MemoItem item,
    required int totalCount,
    required _ActiveZone zone,
    required MemoCategory? activeCategory,
  }) {
    final sw = activeCategory?.swatch;
    final isDeleteZone = zone == _ActiveZone.deleteUp;
    final isNextZone =
        zone == _ActiveZone.nextLeft || zone == _ActiveZone.nextRight;

    Color cardBg = MonetPalette.surface;
    Color borderColor = MonetPalette.divider;
    Color bodyColor = MonetPalette.ink;
    Color subColor = MonetPalette.inkMuted;

    if (sw != null) {
      cardBg = sw.background;
      borderColor = sw.border;
      bodyColor = sw.foreground;
      subColor = sw.foreground.withValues(alpha: 0.72);
    } else if (isDeleteZone) {
      cardBg = MonetPalette.dangerBg;
      borderColor = const Color(0xFFE0B8B4);
      bodyColor = MonetPalette.dangerFg;
      subColor = MonetPalette.dangerFg.withValues(alpha: 0.75);
    } else if (isNextZone) {
      cardBg = const Color(0xFFF4F1EA);
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 115),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.fromLTRB(20, 14, 14, 14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: borderColor,
          width: (sw != null || isDeleteZone) ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 顶部栏：时间 / 实时手势胶囊印章 + 单枚编辑按钮
          SizedBox(
            height: 34,
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 140),
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: ScaleTransition(
                          scale: Tween<double>(
                            begin: 0.92,
                            end: 1.0,
                          ).animate(anim),
                          alignment: Alignment.centerLeft,
                          child: child,
                        ),
                      ),
                      child: _buildHeaderStatus(
                        item: item,
                        zone: zone,
                        activeCategory: activeCategory,
                        subColor: subColor,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: '编辑',
                  onPressed: () => widget.onEdit(item),
                  icon: Icon(Icons.edit_outlined, size: 18.5, color: subColor),
                ),
              ],
            ),
          ),
          Divider(
            height: 10,
            color: (sw != null || isDeleteZone)
                ? bodyColor.withValues(alpha: 0.14)
                : MonetPalette.divider,
          ),

          // 大幅正文阅读区
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 10, right: 6),
              child: Text(
                item.content,
                maxLines: 11,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 17,
                  height: 1.64,
                  color: bodyColor,
                ),
              ),
            ),
          ),

          // 底部极轻手势指引条（拖拽开始时自动淡出保持牌面纯净）
          AnimatedOpacity(
            opacity: _isDragging ? 0.0 : 1.0,
            duration: const Duration(milliseconds: 140),
            child: Padding(
              padding: const EdgeInsets.only(top: 8, right: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    '↑ 上划删除',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: MonetPalette.inkHint,
                    ),
                  ),
                  if (totalCount > 1)
                    const Text(
                      '← 左右下一张 →',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: MonetPalette.inkHint,
                      ),
                    ),
                  const Text(
                    '↓ 拖入分类',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: MonetPalette.inkHint,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderStatus({
    required MemoItem item,
    required _ActiveZone zone,
    required MemoCategory? activeCategory,
    required Color subColor,
  }) {
    if (zone == _ActiveZone.bucket && activeCategory != null) {
      final sw = activeCategory.swatch;
      return Container(
        key: ValueKey('bucket_${activeCategory.id}'),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          '↓ 归入 · ${activeCategory.name}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: sw.foreground,
          ),
        ),
      );
    }

    if (zone == _ActiveZone.deleteUp) {
      return Container(
        key: const ValueKey('zone_delete'),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
        decoration: BoxDecoration(
          color: MonetPalette.dangerFg,
          borderRadius: BorderRadius.circular(999),
        ),
        child: const Text(
          '↑ 松手删除',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: MonetPalette.canvas,
          ),
        ),
      );
    }

    if (zone == _ActiveZone.nextLeft || zone == _ActiveZone.nextRight) {
      final isLeft = zone == _ActiveZone.nextLeft;
      return Container(
        key: ValueKey('zone_next_$isLeft'),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
        decoration: BoxDecoration(
          color: MonetPalette.ink,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          isLeft ? '← 下一张' : '下一张 →',
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: MonetPalette.canvas,
          ),
        ),
      );
    }

    return Text(
      TimeFormat.relative(item.createdAt),
      key: const ValueKey('zone_time'),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: 12.5, color: subColor),
    );
  }
}
