// lib/src/core/theme/app_theme.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTheme {
  // --- ORIGINAL COLORS (Unchanged) ---
  // All your pages can still access these static properties without causing errors.
  static const Color primaryColor = Color(0xFF0164E5);
  static const Color accentColor = Color(0xFF42A5F5);
  static const Color backgroundColor = Color(0xFFF5F7FA);
  static const Color textColor = Color(0xFF1A202C);
  static const Color secondaryTextColor = Color(0xFF718096);

  // --- DARK MODE COLORS ---
  static const Color _darkBackgroundColor = Color(0xFF1A202C);
  static const Color _darkCardColor = Color(0xFF2D3748);
  static const Color _darkTextColor = Color(0xFFEDF2F7);
  static const Color _darkSecondaryTextColor = Color(0xFFA0AEC0);

  // --- ORIGINAL TEXT STYLES (Unchanged) ---
  static TextTheme get textTheme {
    const defaultTextStyle = TextStyle(color: textColor);
    final baseTextTheme = GoogleFonts.poppinsTextTheme(TextTheme(
      headlineLarge:
          defaultTextStyle.copyWith(fontWeight: FontWeight.bold, fontSize: 22),
      titleMedium:
          defaultTextStyle.copyWith(fontWeight: FontWeight.w600, fontSize: 16),
      bodyLarge: defaultTextStyle.copyWith(fontSize: 16),
      bodyMedium:
          defaultTextStyle.copyWith(fontSize: 14, color: secondaryTextColor),
    ));
    return baseTextTheme;
  }

  // --- ORIGINAL THEME DATA (Now points to the new method for light mode) ---
  static ThemeData get themeData {
    // This ensures any part of your app still calling AppTheme.themeData will work perfectly.
    return getThemeData(isDark: false);
  }

  // --- NEW THEME GENERATOR METHOD ---
  // This is the only new logic. It builds either a light or dark theme.
  static ThemeData getThemeData({required bool isDark}) {
    if (isDark) {
      // Return Dark Theme
      return ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        primaryColor: primaryColor,
        scaffoldBackgroundColor: _darkBackgroundColor,
        cardColor: _darkCardColor,
        appBarTheme: AppBarTheme(
          backgroundColor: _darkBackgroundColor,
          elevation: 0,
          iconTheme: const IconThemeData(color: _darkTextColor),
          titleTextStyle: GoogleFonts.poppins(
              color: _darkTextColor, fontWeight: FontWeight.bold, fontSize: 20),
        ),
        textTheme: GoogleFonts.poppinsTextTheme(const TextTheme(
          headlineLarge: TextStyle(
              fontWeight: FontWeight.bold, fontSize: 22, color: _darkTextColor),
          titleMedium: TextStyle(
              fontWeight: FontWeight.w600, fontSize: 16, color: _darkTextColor),
          bodyLarge: TextStyle(fontSize: 16, color: _darkTextColor),
          bodyMedium: TextStyle(fontSize: 14, color: _darkSecondaryTextColor),
        )),
        colorScheme: ColorScheme.fromSeed(
          seedColor: primaryColor,
          brightness: Brightness.dark,
        ),
      );
    }

    // Return Light Theme (Your original themeData)
    return ThemeData(
      primaryColor: primaryColor,
      scaffoldBackgroundColor: backgroundColor,
      appBarTheme: AppBarTheme(
        backgroundColor: backgroundColor,
        elevation: 0,
        iconTheme: const IconThemeData(color: textColor),
        titleTextStyle: textTheme.headlineLarge?.copyWith(fontSize: 20) ??
            const TextStyle(),
      ),
      textTheme: textTheme,
      colorScheme: ColorScheme.fromSeed(
          seedColor: primaryColor, brightness: Brightness.light),
      useMaterial3: true,
    );
  }
}
