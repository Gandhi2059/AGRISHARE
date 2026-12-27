import 'package:flutter/material.dart';

/// Centralized Krishi Sathi (कृषि साथी) brand identity constants.
/// Palette inspired by Nepal's terraced hills, paddy fields, golden harvest,
/// Himalayan skies, rich soil, and warm handmade lokta paper.
abstract final class Brand {
  // Names & Taglines
  static const String appName = 'Krishi Sathi';
  static const String nepaliName = 'कृषि साथी';
  static const String fullName = 'कृषि साथी | Krishi Sathi';
  static const String nepaliTagline = 'सँगै कृषि, सँगै समृद्धि।';
  static const String englishTagline = 'Your Farm. Your Machinery. Our Community.';

  // Brand Asset Paths
  static const String logoTransparent = 'assets/branding/krishi_sathi_logo_transparent.png';
  static const String logoMain = 'assets/branding/krishi_sathi_logo.png';
  static const String splashLogo = 'assets/branding/krishi_sathi_splash.png';

  // Authentic Nepali Brand Palette
  static const Color primaryGreen = Color(0xFF1B5E20); // Forest Green
  static const Color secondaryGreen = Color(0xFF43A047); // Paddy Green
  static const Color lightGreen = Color(0xFF8BC34A); // Young Shoot
  static const Color accentOrange = Color(0xFFF9A825); // Golden Harvest
  static const Color himalayanBlue = Color(0xFF1976D2); // Himalayan Blue
  static const Color himalayanBlueSoft = Color(0xFFE8F1FC);
  static const Color earthBrown = Color(0xFF6D4C41); // Earth Brown
  static const Color warmBackground = Color(0xFFFAF9F4); // Warm Background
  static const Color white = Color(0xFFFFFFFF);

  // Neutral / Surface Tokens derived from the warm Nepali palette
  static const Color surfaceTint = warmBackground;
  static const Color softGreen = Color(0xFFEDF5ED);
  static const Color softGold = Color(0xFFFFF8E1);
  static const Color softEarth = Color(0xFFF3EFEA);
  static const Color borderColor = Color(0xFFE3E1D6);
  static const Color textPrimary = Color(0xFF1C241D);
  static const Color textSecondary = Color(0xFF566057);
  static const Color danger = Color(0xFFC62828);
  static const Color dangerSoft = Color(0xFFFDECEA);

  // Typography
  static const String primaryFont = 'Poppins';
  static const List<String> fontFallbacks = ['NotoSansDevanagari'];
}
