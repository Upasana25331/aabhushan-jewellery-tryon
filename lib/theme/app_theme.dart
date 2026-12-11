import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Soft "champagne gold + blush + cream" palette.
/// (Colours are written with explicit alpha so no deprecated APIs are needed.)
class AppColors {
  static const cream = Color(0xFFFAF5EE);
  static const blush = Color(0xFFF3DDD6);
  static const blushLight = Color(0xFFF9EBE5);
  static const gold = Color(0xFFC9A66B);
  static const goldDark = Color(0xFF9A7740);
  static const emerald = Color(0xFF1F4D3A);
  static const ink = Color(0xFF2B2623);
  static const inkSoft = Color(0xFF7A6E66);
  static const line = Color(0x33C9A66B); // gold, 20 % opacity
  static const frost = Color(0xE6FAF5EE); // cream, 90 % opacity
  static const frostButton = Color(0x99FFFFFF); // white, 60 % opacity
  static const heart = Color(0xFFB5475F);
}

/// Serif headings (Cormorant Garamond).
TextStyle displayStyle({
  double size = 28,
  FontWeight weight = FontWeight.w600,
  Color color = AppColors.ink,
}) =>
    GoogleFonts.cormorantGaramond(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: 1.1,
    );

/// Clean sans body text (Jost).
TextStyle bodyStyle({
  double size = 14,
  FontWeight weight = FontWeight.w400,
  Color color = AppColors.ink,
  double letterSpacing = 0,
}) =>
    GoogleFonts.jost(
      fontSize: size,
      fontWeight: weight,
      color: color,
      letterSpacing: letterSpacing,
    );

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.gold,
    brightness: Brightness.light,
  ).copyWith(
    primary: AppColors.emerald,
    onPrimary: Colors.white,
    surface: AppColors.cream,
  );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme);
  return base.copyWith(
    scaffoldBackgroundColor: AppColors.cream,
    textTheme: GoogleFonts.jostTextTheme(base.textTheme).apply(
      bodyColor: AppColors.ink,
      displayColor: AppColors.ink,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.ink,
      contentTextStyle: bodyStyle(color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
  );
}
