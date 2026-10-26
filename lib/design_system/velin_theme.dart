import 'package:flutter/material.dart';

ThemeData velinTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final colors = dark
      ? const ColorScheme.dark(
          primary: Color(0xFFF5F5F5),
          onPrimary: Color(0xFF151515),
          secondary: Color(0xFFD5D5D5),
          onSecondary: Color(0xFF151515),
          surface: Color(0xFF151515),
          onSurface: Color(0xFFF5F5F5),
          surfaceContainerHighest: Color(0xFF303030),
          outline: Color(0xFF909090),
        )
      : const ColorScheme.light(
          primary: Color(0xFF181818),
          onPrimary: Colors.white,
          secondary: Color(0xFF3C3C3C),
          onSecondary: Colors.white,
          surface: Color(0xFFFAFAFA),
          onSurface: Color(0xFF181818),
          surfaceContainerHighest: Color(0xFFEDEDED),
          outline: Color(0xFF747474),
        );
  return ThemeData(
    useMaterial3: true,
    colorScheme: colors,
    scaffoldBackgroundColor: colors.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 52),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    sliderTheme: const SliderThemeData(
      showValueIndicator: ShowValueIndicator.onDrag,
    ),
    visualDensity: VisualDensity.standard,
  );
}
