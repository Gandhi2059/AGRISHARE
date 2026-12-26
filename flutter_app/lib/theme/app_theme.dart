import 'package:flutter/material.dart';

import 'brand.dart';

/// Centralized Krishi Sathi Material 3 theme using the official brand palette
/// and Poppins + Noto Sans Devanagari typography.
class AppTheme {
  static ThemeData get theme {
    const scheme = ColorScheme.light(
      primary: Brand.primaryGreen,
      onPrimary: Brand.white,
      primaryContainer: Brand.softGreen,
      onPrimaryContainer: Brand.primaryGreen,
      secondary: Brand.secondaryGreen,
      onSecondary: Brand.white,
      secondaryContainer: Color(0xFFDCEDC8),
      onSecondaryContainer: Brand.primaryGreen,
      tertiary: Brand.accentOrange,
      onTertiary: Brand.textPrimary,
      surface: Brand.white,
      onSurface: Brand.textPrimary,
      surfaceContainerHighest: Brand.surfaceTint,
      error: Brand.danger,
      onError: Brand.white,
      outline: Brand.borderColor,
    );

    const baseTextTheme = TextTheme(
      displaySmall: TextStyle(fontWeight: FontWeight.w700, color: Brand.textPrimary),
      headlineMedium: TextStyle(fontWeight: FontWeight.w700, color: Brand.textPrimary),
      headlineSmall: TextStyle(fontWeight: FontWeight.w700, color: Brand.textPrimary),
      titleLarge: TextStyle(fontWeight: FontWeight.w700, color: Brand.textPrimary),
      titleMedium: TextStyle(fontWeight: FontWeight.w600, color: Brand.textPrimary),
      titleSmall: TextStyle(fontWeight: FontWeight.w600, color: Brand.textPrimary),
      bodyLarge: TextStyle(fontWeight: FontWeight.w400, color: Brand.textPrimary),
      bodyMedium: TextStyle(fontWeight: FontWeight.w400, color: Brand.textPrimary),
      bodySmall: TextStyle(fontWeight: FontWeight.w400, color: Brand.textSecondary),
      labelLarge: TextStyle(fontWeight: FontWeight.w600),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: Brand.surfaceTint,
      fontFamily: Brand.primaryFont,
      fontFamilyFallback: Brand.fontFallbacks,
      textTheme: baseTextTheme,
      appBarTheme: const AppBarTheme(
        backgroundColor: Brand.primaryGreen,
        foregroundColor: Brand.white,
        elevation: 0,
        centerTitle: false,
        surfaceTintColor: Colors.transparent,
        iconTheme: IconThemeData(color: Brand.white),
        actionsIconTheme: IconThemeData(color: Brand.white),
        titleTextStyle: TextStyle(
          fontFamily: Brand.primaryFont,
          fontFamilyFallback: Brand.fontFallbacks,
          fontSize: 19,
          fontWeight: FontWeight.w700,
          color: Brand.white,
        ),
      ),
      cardTheme: CardThemeData(
        color: Brand.white,
        elevation: 1.5,
        shadowColor: Colors.black.withValues(alpha: 0.08),
        margin: const EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Brand.borderColor, width: 0.8),
        ),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: Brand.white,
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        prefixIconColor: Brand.primaryGreen,
        suffixIconColor: Brand.textSecondary,
        labelStyle: TextStyle(color: Brand.textSecondary),
        hintStyle: TextStyle(color: Color(0xFF839284)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
          borderSide: BorderSide(color: Brand.borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
          borderSide: BorderSide(color: Brand.borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
          borderSide: BorderSide(color: Brand.secondaryGreen, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
          borderSide: BorderSide(color: Brand.danger),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: Brand.primaryGreen,
          foregroundColor: Brand.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontFamily: Brand.primaryFont,
            fontFamilyFallback: Brand.fontFallbacks,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: Brand.primaryGreen,
          side: const BorderSide(color: Brand.secondaryGreen, width: 1.2),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontFamily: Brand.primaryFont,
            fontFamilyFallback: Brand.fontFallbacks,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: Brand.primaryGreen,
          textStyle: const TextStyle(
            fontFamily: Brand.primaryFont,
            fontFamilyFallback: Brand.fontFallbacks,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Brand.white,
        indicatorColor: Brand.softGreen,
        elevation: 4,
        surfaceTintColor: Colors.transparent,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: Brand.primaryGreen);
          }
          return const IconThemeData(color: Brand.textSecondary);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          return TextStyle(
            fontFamily: Brand.primaryFont,
            fontFamilyFallback: Brand.fontFallbacks,
            fontSize: 11,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? Brand.primaryGreen
                : Brand.textSecondary,
          );
        }),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Brand.softGreen,
        selectedColor: Brand.lightGreen.withValues(alpha: 0.35),
        labelStyle: const TextStyle(
          fontFamily: Brand.primaryFont,
          fontFamilyFallback: Brand.fontFallbacks,
          fontWeight: FontWeight.w600,
          color: Brand.primaryGreen,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: Brand.secondaryGreen,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: Brand.textPrimary,
        contentTextStyle: const TextStyle(
          fontFamily: Brand.primaryFont,
          fontFamilyFallback: Brand.fontFallbacks,
          color: Brand.white,
          fontSize: 13,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        behavior: SnackBarBehavior.floating,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: Brand.accentOrange,
        foregroundColor: Brand.textPrimary,
      ),
      dividerTheme: const DividerThemeData(
        color: Brand.borderColor,
        space: 1,
      ),
    );
  }
}
