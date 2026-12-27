import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/memo_database.dart';
import 'screens/capture_screen.dart';
import 'screens/library_screen.dart';
import 'screens/triage_screen.dart';
import 'state/memo_controller.dart';
import 'theme/monet_theme.dart';
import 'widgets/settings_backup_sheet.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: MonetPalette.canvas,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(const MemoBootstrap());
}

/// 同步首帧挂载壳层：防止部分安卓定制系统启动重绘丢弃 pre-runApp 平台通道响应导致黑屏
class MemoBootstrap extends StatefulWidget {
  const MemoBootstrap({super.key});

  @override
  State<MemoBootstrap> createState() => _MemoBootstrapState();
}

class _MemoBootstrapState extends State<MemoBootstrap> {
  MemoController? _controller;

  @override
  void initState() {
    super.initState();
    _initStorage();
  }

  Future<void> _initStorage() async {
    final db = await MemoDatabase.instance();
    final ctrl = MemoController(db);
    await ctrl.refresh();
    if (!mounted) return;
    setState(() => _controller = ctrl);
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _controller;
    if (ctrl == null) {
      return MaterialApp(
        title: 'MEMO',
        debugShowCheckedModeBanner: false,
        theme: MonetPalette.buildTheme(),
        home: const Scaffold(backgroundColor: MonetPalette.canvas),
      );
    }
    return MemoApp(controller: ctrl);
  }
}

class MemoApp extends StatelessWidget {
  final MemoController controller;

  const MemoApp({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MEMO',
      debugShowCheckedModeBanner: false,
      theme: MonetPalette.buildTheme(),
      home: MemoHomeShell(controller: controller),
    );
  }
}

/// 主页面壳层：「新建 · 未分类 · 全部」左右跟手滑动 + 底栏莫奈滑块实时插值过渡
class MemoHomeShell extends StatefulWidget {
  final MemoController controller;

  const MemoHomeShell({super.key, required this.controller});

  @override
  State<MemoHomeShell> createState() => _MemoHomeShellState();
}

class _MemoHomeShellState extends State<MemoHomeShell> {
  late final PageController _pageController;
  int _lastPulse = 0;
  bool _badgePop = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(
      initialPage: widget.controller.activeTabIndex,
    );
    _lastPulse = widget.controller.capturePulse;
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _pageController.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    // 当通过代码修改 activeTabIndex 时同步平滑滚动 PageView
    final target = widget.controller.activeTabIndex;
    if (_pageController.hasClients) {
      final current = (_pageController.page ?? target).round();
      if (current != target) {
        _pageController.animateToPage(
          target,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        );
      }
    }

    // 新建保存时触发底栏「未分类」角标轻弹动画
    if (widget.controller.capturePulse != _lastPulse) {
      _lastPulse = widget.controller.capturePulse;
      setState(() => _badgePop = true);
      Future<void>.delayed(const Duration(milliseconds: 220), () {
        if (mounted) setState(() => _badgePop = false);
      });
    }
  }

  void _jumpToTab(int index) {
    if (index != 0) {
      FocusManager.instance.primaryFocus?.unfocus();
    }
    widget.controller.setTabIndex(index);
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  Color _interpolatedPillColor(double page) {
    final c0 = MonetPalette.of(0).background; // 新建：睡莲青
    final c1 = MonetPalette.of(3).background; // 未分类：日出杏
    final c2 = MonetPalette.of(4).background; // 全部：紫藤紫
    final clamped = page.clamp(0.0, 2.0);
    if (clamped <= 1.0) {
      return Color.lerp(c0, c1, clamped) ?? c0;
    }
    return Color.lerp(c1, c2, clamped - 1.0) ?? c2;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final uncategorizedCount = widget.controller.uncategorizedMemos.length;

        return Scaffold(
          body: PageView(
            controller: _pageController,
            physics: const BouncingScrollPhysics(),
            onPageChanged: (index) {
              if (index != 0) {
                FocusManager.instance.primaryFocus?.unfocus();
              }
              widget.controller.setTabIndex(index);
            },
            children: [
              _KeepAlivePage(
                child: CaptureScreen(
                  controller: widget.controller,
                  onOpenSettings: () =>
                      showSettingsBackupSheet(context, widget.controller),
                ),
              ),
              _KeepAlivePage(
                child: TriageScreen(controller: widget.controller),
              ),
              _KeepAlivePage(
                child: LibraryScreen(
                  controller: widget.controller,
                  onOpenSettings: () =>
                      showSettingsBackupSheet(context, widget.controller),
                ),
              ),
            ],
          ),
          bottomNavigationBar: SafeArea(
            top: false,
            child: Container(
              margin: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: MonetPalette.surfaceWarm,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: MonetPalette.divider),
              ),
              child: AnimatedBuilder(
                animation: _pageController,
                builder: (context, _) {
                  final rawPage = _pageController.hasClients
                      ? (_pageController.page ??
                            widget.controller.activeTabIndex.toDouble())
                      : widget.controller.activeTabIndex.toDouble();
                  final page = rawPage.clamp(0.0, 2.0);
                  final nearestTab = page.round();

                  return Stack(
                    alignment: Alignment.center,
                    children: [
                      // 1:1 跟随手势滑动的莫奈背景滑块
                      Positioned.fill(
                        child: Align(
                          alignment: Alignment(page - 1.0, 0),
                          child: FractionallySizedBox(
                            widthFactor: 1 / 3,
                            heightFactor: 1.0,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: _interpolatedPillColor(page),
                                borderRadius: BorderRadius.circular(13),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          _buildNavItem(
                            index: 0,
                            selected: nearestTab == 0,
                            icon: Icons.add_box_outlined,
                            label: '新建',
                            activeFg: MonetPalette.of(0).foreground,
                          ),
                          _buildNavItem(
                            index: 1,
                            selected: nearestTab == 1,
                            icon: Icons.inbox_outlined,
                            label: '未分类',
                            badgeCount: uncategorizedCount,
                            activeFg: MonetPalette.of(3).foreground,
                          ),
                          _buildNavItem(
                            index: 2,
                            selected: nearestTab == 2,
                            icon: Icons.notes_rounded,
                            label: '全部',
                            activeFg: MonetPalette.of(4).foreground,
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildNavItem({
    required int index,
    required bool selected,
    required IconData icon,
    required String label,
    required Color activeFg,
    int badgeCount = 0,
  }) {
    final fg = selected ? activeFg : MonetPalette.inkMuted;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _jumpToTab(index),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: fg),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: fg,
                  ),
                ),
              ),
              if (badgeCount > 0) ...[
                const SizedBox(width: 5),
                AnimatedScale(
                  scale: (index == 1 && _badgePop) ? 1.28 : 1.0,
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutBack,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: selected ? activeFg : MonetPalette.ink,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$badgeCount',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: MonetPalette.canvas,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _KeepAlivePage extends StatefulWidget {
  final Widget child;

  const _KeepAlivePage({required this.child});

  @override
  State<_KeepAlivePage> createState() => _KeepAlivePageState();
}

class _KeepAlivePageState extends State<_KeepAlivePage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
