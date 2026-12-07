import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../state/memo_controller.dart';
import '../theme/monet_theme.dart';
import '../widgets/motion_widgets.dart';

/// 第一页：「新建」（极致干净的白纸书写体验 + 轻盈上浮保存动画）
class CaptureScreen extends StatefulWidget {
  final MemoController controller;
  final VoidCallback onOpenSettings;

  const CaptureScreen({
    super.key,
    required this.controller,
    required this.onOpenSettings,
  });

  @override
  State<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends State<CaptureScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _textController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  late final AnimationController _saveAnimController;
  late final Animation<double> _cardScaleAnim;
  late final Animation<Offset> _cardSlideAnim;
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    _saveAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
    _cardScaleAnim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.975), weight: 45),
      TweenSequenceItem(tween: Tween(begin: 0.975, end: 1.0), weight: 55),
    ]).animate(
      CurvedAnimation(parent: _saveAnimController, curve: Curves.easeOutCubic),
    );
    _cardSlideAnim = TweenSequence<Offset>([
      TweenSequenceItem(
        tween: Tween(begin: Offset.zero, end: const Offset(0, -0.018)),
        weight: 45,
      ),
      TweenSequenceItem(
        tween: Tween(begin: const Offset(0, -0.018), end: Offset.zero),
        weight: 55,
      ),
    ]).animate(
      CurvedAnimation(parent: _saveAnimController, curve: Curves.easeOutCubic),
    );

    _textController.addListener(() {
      final nonEmpty = _textController.text.trim().isNotEmpty;
      if (nonEmpty != _hasText) {
        setState(() => _hasText = nonEmpty);
      }
    });
  }

  @override
  void dispose() {
    _saveAnimController.dispose();
    _textController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _submitMemo() async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;

    HapticFeedback.lightImpact();
    _saveAnimController.forward(from: 0);
    _textController.clear();
    await widget.controller.quickCapture(text);
    if (!mounted) return;
    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 极简顶栏：仅保留标题与设置图标
            Row(
              children: [
                const Text(
                  'MEMO',
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                    color: MonetPalette.ink,
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: '设置',
                  onPressed: widget.onOpenSettings,
                  icon: const Icon(
                    Icons.settings_outlined,
                    size: 21,
                    color: MonetPalette.inkMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // 纯净输入画布（点击空白即落焦，同时不拦截左右滑页手势）
            Expanded(
              child: SlideTransition(
                position: _cardSlideAnim,
                child: ScaleTransition(
                  scale: _cardScaleAnim,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _focusNode.requestFocus(),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
                      decoration: BoxDecoration(
                        color: MonetPalette.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: MonetPalette.divider),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: Align(
                              alignment: Alignment.topLeft,
                              child: SingleChildScrollView(
                                child: TextField(
                                  controller: _textController,
                                  focusNode: _focusNode,
                                  minLines: 1,
                                  maxLines: null,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    height: 1.6,
                                    color: MonetPalette.ink,
                                  ),
                                  decoration: const InputDecoration(
                                    border: InputBorder.none,
                                    hintText: '写点什么…',
                                    hintStyle: TextStyle(
                                      fontSize: 16.5,
                                      color: MonetPalette.inkHint,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 180),
                              child: _hasText
                                  ? Padding(
                                      padding: const EdgeInsets.only(right: 6),
                                      child: TextButton(
                                        onPressed: () =>
                                            _textController.clear(),
                                        style: TextButton.styleFrom(
                                          foregroundColor:
                                              MonetPalette.inkMuted,
                                        ),
                                        child: const Text('清空'),
                                      ),
                                    )
                                  : const SizedBox.shrink(),
                            ),
                            ScaleTap(
                              onTap: _hasText ? _submitMemo : null,
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                curve: Curves.easeOutCubic,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 24,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: _hasText
                                      ? MonetPalette.ink
                                      : MonetPalette.surfaceWarm,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  '保存',
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                    color: _hasText
                                        ? MonetPalette.canvas
                                        : MonetPalette.inkHint,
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
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
