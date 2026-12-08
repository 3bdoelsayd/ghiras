import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../constants/app_colors.dart';

class AppTheme {
  static ThemeData get lightTheme => _build(AppPalette.light, Brightness.light);

  static ThemeData get darkTheme => _build(AppPalette.dark, Brightness.dark);

  static ThemeData _build(AppPalette palette, Brightness brightness) {
    final bool isDark = brightness == Brightness.dark;
    final TextTheme baseText = isDark
        ? GoogleFonts.cairoTextTheme(ThemeData.dark().textTheme)
        : GoogleFonts.cairoTextTheme();

    return ThemeData(
      useMaterial3: false,
      brightness: brightness,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.brandGreen,
        brightness: brightness,
        primary: palette.primary,
        onPrimary: palette.onPrimary,
        secondary: palette.secondary,
        surface: palette.surface,
        onSurface: palette.textPrimary,
      ),
      textTheme: baseText.apply(
        bodyColor: palette.textPrimary,
        displayColor: palette.textPrimary,
      ),
      primaryTextTheme: baseText.apply(
        bodyColor: palette.textPrimary,
        displayColor: palette.textPrimary,
      ),
      scaffoldBackgroundColor: palette.background,
      canvasColor: palette.background,
      cardColor: palette.surface,
      dividerColor: palette.divider,
      dialogBackgroundColor: palette.surface,
      hintColor: palette.textMuted,
      disabledColor: palette.textMuted,
      iconTheme: IconThemeData(color: palette.textPrimary),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: palette.textPrimary,
        elevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: palette.textPrimary),
        titleTextStyle: TextStyle(
          color: palette.textPrimary,
          fontSize: 24,
          fontWeight: FontWeight.w800,
          fontFamily: 'Cairo',
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
      ),
      dividerTheme: DividerThemeData(color: palette.divider, thickness: 1),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: palette.primary,
        selectionColor: palette.primary.withOpacity(0.25),
        selectionHandleColor: palette.primary,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: palette.primary),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? palette.primaryFill
              : null,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? palette.primary.withOpacity(0.5)
              : null,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: palette.textPrimary,
        contentTextStyle: TextStyle(
          fontFamily: 'Cairo',
          color: palette.background,
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
