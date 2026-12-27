import 'package:flutter/material.dart';

import 'brand.dart';

/// Centralized Krishi Sathi Material 3 theme.
/// Restrained, flat editorial surfaces on warm `#FAF9F4` paper with Forest Green,
/// Paddy Green, Golden Harvest, Himalayan Blue, and Earth Brown accents.
class AppTheme {
  static ThemeData get theme {
    const scheme = ColorScheme.light(
      primary: Brand.primaryGreen,
      onPrimary: Brand.white,
      primaryContainer: Brand.softGreen,
      onPrimaryContainer: Brand.primaryGreen,
      secondary: Brand.secondaryGreen,
      onSecondary: Brand.white,
      secondaryContainer: Brand.himalayanBlueSoft,
      onSecondaryContainer: Brand.himalayanBlue,
      tertiary: Brand.accentOrange,
      onTertiary: Brand.textPrimary,
      surface: Brand.white,
      onSurface: Brand.textPrimary,
      surfaceContainerHighest: Brand.warmBackground,
      error: Brand.danger,
      onError: Brand.white,
      outline: Brand.borderColor,
    );

    const baseTextTheme = TextTheme(
      displaySmall: TextStyle(fontWeight: FontWeight.w700, color: Brand.textPrimary, height: 1.25),
      headlineMedium: TextStyle(fontWeight: FontWeight.w700, color: Brand.textPrimary, height: 1.28),
      headlineSmall: TextStyle(fontWeight: FontWeight.w700, color: Brand.textPrimary, height: 1.3),
      titleLarge: TextStyle(fontWeight: FontWeight.w700, color: Brand.textPrimary, height: 1.3),
      titleMedium: TextStyle(fontWeight: FontWeight.w600, color: Brand.textPrimary, height: 1.35),
      titleSmall: TextStyle(fontWeight: FontWeight.w600, color: Brand.textPrimary, height: 1.35),
      bodyLarge: TextStyle(fontWeight: FontWeight.w400, color: Brand.textPrimary, height: 1.45),
      bodyMedium: TextStyle(fontWeight: FontWeight.w400, color: Brand.textPrimary, height: 1.45),
      bodySmall: TextStyle(fontWeight: FontWeight.w400, color: Brand.textSecondary, height: 1.4),
      labelLarge: TextStyle(fontWeight: FontWeight.w600, height: 1.25),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: Brand.warmBackground,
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
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: Brand.white,
          height: 1.3,
        ),
      ),
      cardTheme: const CardThemeData(
        color: Brand.white,
        elevation: 0,
        shadowColor: Colors.transparent,
        margin: EdgeInsets.symmetric(vertical: 5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
          side: BorderSide(color: Brand.borderColor, width: 1),
        ),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: Brand.white,
        contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        prefixIconColor: Brand.primaryGreen,
        suffixIconColor: Brand.textSecondary,
        labelStyle: TextStyle(color: Brand.textSecondary),
        hintStyle: TextStyle(color: Color(0xFF838C84)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
          borderSide: BorderSide(color: Brand.borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
          borderSide: BorderSide(color: Brand.borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
          borderSide: BorderSide(color: Brand.primaryGreen, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(12)),
          borderSide: BorderSide(color: Brand.danger),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: Brand.primaryGreen,
          foregroundColor: Brand.white,
          elevation: 0,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontFamily: Brand.primaryFont,
            fontFamilyFallback: Brand.fontFallbacks,
            fontWeight: FontWeight.w600,
            fontSize: 14,
            height: 1.25,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: Brand.primaryGreen,
          side: const BorderSide(color: Brand.borderColor, width: 1.2),
          minimumSize: const Size(0, 46),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          backgroundColor: Brand.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontFamily: Brand.primaryFont,
            fontFamilyFallback: Brand.fontFallbacks,
            fontWeight: FontWeight.w600,
            fontSize: 14,
            height: 1.25,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: Brand.primaryGreen,
          minimumSize: const Size(44, 44),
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
        elevation: 0,
        height: 68,
        surfaceTintColor: Colors.transparent,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: Brand.primaryGreen, size: 23);
          }
          return const IconThemeData(color: Brand.textSecondary, size: 22);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          return TextStyle(
            fontFamily: Brand.primaryFont,
            fontFamilyFallback: Brand.fontFallbacks,
            fontSize: 11,
            height: 1.25,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? Brand.primaryGreen
                : Brand.textSecondary,
          );
        }),
      ),
      chipTheme: const ChipThemeData(
        backgroundColor: Brand.softGreen,
        selectedColor: Color(0xFFD5EBD6),
        side: BorderSide(color: Brand.borderColor),
        labelStyle: TextStyle(
          fontFamily: Brand.primaryFont,
          fontFamilyFallback: Brand.fontFallbacks,
          fontWeight: FontWeight.w600,
          fontSize: 12,
          color: Brand.primaryGreen,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: Brand.secondaryGreen,
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: Brand.textPrimary,
        contentTextStyle: TextStyle(
          fontFamily: Brand.primaryFont,
          fontFamilyFallback: Brand.fontFallbacks,
          color: Brand.white,
          fontSize: 13,
          height: 1.35,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
        behavior: SnackBarBehavior.floating,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: Brand.primaryGreen,
        foregroundColor: Brand.white,
        elevation: 1,
      ),
      dividerTheme: const DividerThemeData(
        color: Brand.borderColor,
        space: 1,
        thickness: 1,
      ),
    );
  }
}
