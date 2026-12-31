import 'package:flutter/material.dart';
import 'palette.dart';

class AppTheme {
  static final ThemeData light = ThemeData(
    useMaterial3: true,
    fontFamily: 'DMSans',
    fontFamilyFallback: const [
      'NotoNaskhArabic',
      'NotoSansDevanagari',
      'Inter',
    ],
    iconTheme: const IconThemeData(color: Palette.ink),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 52),
        textStyle: const TextStyle(
          fontFamily: 'DMSans',
          fontWeight: FontWeight.w600,
          fontSize: 17,
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
    ),
    colorScheme: ColorScheme.fromSeed(
      seedColor: Palette.action,
      primary: Palette.action,
      surface: Colors.white,
      brightness: Brightness.light,
    ),
    scaffoldBackgroundColor: Palette.canvas,
    popupMenuTheme: PopupMenuThemeData(
      elevation: 5,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(40)),
      ),
    ),
    chipTheme: const ChipThemeData(
      side: BorderSide.none,
      backgroundColor: Palette.composer,
      selectedColor: Color(0xffcfdeff),
      shape: StadiumBorder(),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: Palette.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
    ),
    textTheme: const TextTheme(
      bodyLarge: TextStyle(color: Palette.ink, fontSize: 16, height: 1.5),
      bodyMedium: TextStyle(color: Palette.ink, fontSize: 14, height: 1.5),
      bodySmall: TextStyle(color: Palette.muted, fontSize: 12, height: 1.5),
      titleLarge: TextStyle(
        color: Palette.ink,
        fontSize: 24,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.8,
      ),
      titleMedium: TextStyle(
        color: Palette.ink,
        fontSize: 18,
        fontWeight: FontWeight.w500,
        letterSpacing: -0.5,
      ),
    ),
    dividerColor: Palette.line,
    splashFactory: InkSparkle.splashFactory,
    inputDecorationTheme: const InputDecorationTheme(
      border: InputBorder.none,
      hintStyle: TextStyle(color: Palette.muted, fontSize: 16),
    ),
  );
}
