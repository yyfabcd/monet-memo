import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 单款莫奈扁平色板定义（纯色块底色 + 高对比专属深色墨水字）
class MonetSwatch {
  final int index;
  final String name;
  final String inspiration;
  final Color background;
  final Color foreground;
  final Color border;

  const MonetSwatch({
    required this.index,
    required this.name,
    required this.inspiration,
    required this.background,
    required this.foreground,
    required this.border,
  });
}

/// MEMO 全局莫奈多色块纯扁平设计系统（零阴影）
class MonetPalette {
  MonetPalette._();

  // 画布与基础中性色
  static const Color canvas = Color(0xFFF8F6F1); // 亚麻暖白画布
  static const Color surface = Color(0xFFFFFFFF); // 纯净白卡
  static const Color surfaceWarm = Color(0xFFF0EDE5); // 柔和暖灰底槽
  static const Color divider = Color(0xFFE4E0D6); // 极细分割线
  static const Color ink = Color(0xFF2C3338); // 主文字炭灰
  static const Color inkMuted = Color(0xFF737B80); // 次要文字岩灰
  static const Color inkHint = Color(0xFFA0A7AB); // 占位浅灰
  static const Color dangerBg = Color(0xFFF2D7D5);
  static const Color dangerFg = Color(0xFF6E2C28);

  /// 内置 8 款印象派莫奈精选色板
  static const List<MonetSwatch> swatches = [
    MonetSwatch(
      index: 0,
      name: '睡莲青',
      inspiration: 'Water Lilies',
      background: Color(0xFFCFE0DC),
      foreground: Color(0xFF233E39),
      border: Color(0xFFB5CCC7),
    ),
    MonetSwatch(
      index: 1,
      name: '晨雾蓝',
      inspiration: 'Morning on the Seine',
      background: Color(0xFFCEDBE8),
      foreground: Color(0xFF243A4E),
      border: Color(0xFFB4C6D8),
    ),
    MonetSwatch(
      index: 2,
      name: '吉维尼绿',
      inspiration: 'Giverny Garden',
      background: Color(0xFFD7E3C8),
      foreground: Color(0xFF314422),
      border: Color(0xFFBFCEAC),
    ),
    MonetSwatch(
      index: 3,
      name: '日出杏',
      inspiration: 'Impression, Sunrise',
      background: Color(0xFFF2DFC4),
      foreground: Color(0xFF523C1E),
      border: Color(0xFFE0C8A6),
    ),
    MonetSwatch(
      index: 4,
      name: '紫藤灰紫',
      inspiration: 'Wisteria',
      background: Color(0xFFDDD4E8),
      foreground: Color(0xFF3E3050),
      border: Color(0xFFC7BBD6),
    ),
    MonetSwatch(
      index: 5,
      name: '睡莲荷粉',
      inspiration: 'Pink Water Lilies',
      background: Color(0xFFEBD4D8),
      foreground: Color(0xFF522E35),
      border: Color(0xFFD9BCC1),
    ),
    MonetSwatch(
      index: 6,
      name: '干草垛黄',
      inspiration: 'Haystacks at Noon',
      background: Color(0xFFEFE5BE),
      foreground: Color(0xFF4D421A),
      border: Color(0xFFDDD1A2),
    ),
    MonetSwatch(
      index: 7,
      name: '塞纳河灰',
      inspiration: 'Mist on the River',
      background: Color(0xFFD2DCE0),
      foreground: Color(0xFF2C3D44),
      border: Color(0xFFBAC7CC),
    ),
  ];

  static MonetSwatch of(int index) {
    if (index < 0 || index >= swatches.length) {
      return swatches[0];
    }
    return swatches[index];
  }

  /// 全局纯扁平 ThemeData（去除一切阴影与水波纹杂色）
  static ThemeData buildTheme() {
    const colorScheme = ColorScheme.light(
      surface: canvas,
      onSurface: ink,
      primary: ink,
      onPrimary: canvas,
      secondary: Color(0xFFCFE0DC),
      onSecondary: Color(0xFF233E39),
      outline: divider,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: canvas,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.black.withValues(alpha: 0.04),
      appBarTheme: const AppBarTheme(
        backgroundColor: canvas,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          systemNavigationBarColor: canvas,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
        titleTextStyle: TextStyle(
          color: ink,
          fontSize: 19,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.4,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        shadowColor: Colors.transparent,
        color: surface,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: divider, width: 1),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: canvas,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: divider, width: 1),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: canvas,
        elevation: 0,
        modalElevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: ink,
        contentTextStyle: const TextStyle(color: canvas, fontSize: 13.5),
        elevation: 0,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dividerTheme: const DividerThemeData(
        color: divider,
        thickness: 1,
        space: 1,
      ),
    );
  }
}
