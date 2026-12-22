import 'package:flutter/material.dart';

/// 零点相机的设计变量。数值来自设计稿 tokens.css。
class AppColors {
  AppColors._();

  static const Color bg = Color(0xFFFAFAF9);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surface2 = Color(0xFFF4F4F5);
  static const Color surface3 = Color(0xFFEFEFF1);
  static const Color text = Color(0xFF18181B);
  static const Color muted = Color(0xFF6B6B73);
  static const Color faint = Color(0xFFA1A1AA);
  static const Color line = Color(0xFFE4E4E7);
  static const Color lineStrong = Color(0xFFD4D4D8);
  static const Color accent = Color(0xFF2563EB);
  static const Color accentSoft = Color(0x142563EB);
  static const Color photoBackdrop = Color(0xFF18181B);
  static const Color danger = Color(0xFFB42318);
  static const Color success = Color(0xFF15803D);
}

class AppRadii {
  AppRadii._();

  static const double sm = 6;
  static const double md = 10;
  static const double lg = 14;
}

class AppShadows {
  AppShadows._();

  static const List<BoxShadow> card = [
    BoxShadow(
      color: Color(0x0F18181B),
      blurRadius: 2,
      offset: Offset(0, 1),
    ),
  ];

  static const List<BoxShadow> photo = [
    BoxShadow(
      color: Color(0x0D18181B),
      blurRadius: 2,
      offset: Offset(0, 1),
    ),
    BoxShadow(
      color: Color(0x0D18181B),
      spreadRadius: 1,
    ),
  ];
}

const List<String> kChineseWeekdays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];

ThemeData buildAppTheme() {
  const colorScheme = ColorScheme.light(
    primary: AppColors.accent,
    onPrimary: Colors.white,
    surface: AppColors.surface,
    onSurface: AppColors.text,
    outline: AppColors.line,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: AppColors.bg,
    canvasColor: AppColors.bg,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    hoverColor: AppColors.surface2,
    dividerColor: AppColors.line,
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: AppColors.text,
      selectionColor: AppColors.accentSoft,
      selectionHandleColor: AppColors.accent,
    ),
    textTheme: const TextTheme(
      bodyMedium: TextStyle(
        color: AppColors.text,
        fontSize: 14,
        height: 1.55,
      ),
      bodySmall: TextStyle(
        color: AppColors.muted,
        fontSize: 12,
        height: 1.55,
      ),
      titleLarge: TextStyle(
        color: AppColors.text,
        fontSize: 24,
        fontWeight: FontWeight.w600,
        height: 1.3,
        letterSpacing: -0.4,
      ),
      titleMedium: TextStyle(
        color: AppColors.text,
        fontSize: 16,
        fontWeight: FontWeight.w600,
        height: 1.3,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      isDense: true,
      hintStyle: const TextStyle(color: AppColors.faint, fontSize: 14),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadii.md),
        borderSide: const BorderSide(color: AppColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadii.md),
        borderSide: const BorderSide(color: AppColors.text),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadii.md),
        borderSide: const BorderSide(color: AppColors.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadii.md),
        borderSide: const BorderSide(color: AppColors.danger),
      ),
    ),
  );
}

/// 页面左、右统一留白。
const EdgeInsets kPagePadding = EdgeInsets.symmetric(horizontal: 20);

TextStyle appTitleStyle({
  double size = 30,
  double letterSpacing = -0.6,
  FontWeight weight = FontWeight.w600,
  Color color = AppColors.text,
}) {
  return TextStyle(
    fontSize: size,
    fontWeight: weight,
    letterSpacing: letterSpacing,
    height: 1.15,
    color: color,
  );
}
