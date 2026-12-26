import 'package:flutter/material.dart';

/// Centralized Krishi Sathi (कृषि साथी) brand identity constants.
/// Use these tokens throughout the app instead of hardcoding colors or strings.
abstract final class Brand {
  // Names & Taglines
  static const String appName = 'Krishi Sathi';
  static const String nepaliName = 'कृषि साथी';
  static const String fullName = 'Krishi Sathi • कृषि साथी';
  static const String nepaliTagline = 'सँगै कृषि, सँगै समृद्धि।';
  static const String englishTagline = 'Your Farm. Your Machinery. Our Community.';

  // Brand Asset Paths
  static const String logoTransparent = 'assets/branding/krishi_sathi_logo_transparent.png';
  static const String logoMain = 'assets/branding/krishi_sathi_logo.png';
  static const String splashLogo = 'assets/branding/krishi_sathi_splash.png';

  // Official Brand Palette
  static const Color primaryGreen = Color(0xFF1B5E20);
  static const Color secondaryGreen = Color(0xFF43A047);
  static const Color lightGreen = Color(0xFF8BC34A);
  static const Color accentOrange = Color(0xFFF9A825);
  static const Color earthBrown = Color(0xFF6D4C41);
  static const Color white = Color(0xFFFFFFFF);

  // Neutral / Surface Tokens derived from palette
  static const Color surfaceTint = Color(0xFFF4F8F4);
  static const Color softGreen = Color(0xFFEAF5EA);
  static const Color borderColor = Color(0xFFD9E6D9);
  static const Color textPrimary = Color(0xFF172618);
  static const Color textSecondary = Color(0xFF556756);
  static const Color danger = Color(0xFFC62828);
  static const Color dangerSoft = Color(0xFFFDECEA);

  // Typography
  static const String primaryFont = 'Poppins';
  static const List<String> fontFallbacks = ['NotoSansDevanagari'];
}
