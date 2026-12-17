import 'package:flutter/material.dart';
import '../core/theme/tokens.dart';

class AppTheme {
  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.light,
      useMaterial3: true,
      scaffoldBackgroundColor: DnColors.bg,
      canvasColor: DnColors.bg,
      colorScheme: const ColorScheme.light(
        surface: DnColors.surface,
        primary: DnColors.action,
        onPrimary: DnColors.onAction,
        secondary: DnColors.action,
        error: DnColors.danger,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: DnColors.chrome,
        foregroundColor: DnColors.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: DnColors.chrome,
        selectedItemColor: DnColors.textPrimary,
        unselectedItemColor: DnColors.textSecondary,
        showUnselectedLabels: true,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: DnColors.surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DnRadius.card),
          side: const BorderSide(color: DnColors.border),
        ),
      ),
      dividerTheme: const DividerThemeData(color: DnColors.border, thickness: 0.5, space: 1),
      iconTheme: const IconThemeData(color: DnColors.textPrimary),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: DnColors.textPrimary),
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          color: DnColors.textPrimary,
          fontSize: 32,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
        headlineMedium: TextStyle(
          color: DnColors.textPrimary,
          fontSize: 24,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
        ),
        titleLarge: TextStyle(
          color: DnColors.textPrimary,
          fontSize: 17,
          fontWeight: FontWeight.w600,
        ),
        bodyLarge: TextStyle(
          color: DnColors.textPrimary,
          fontSize: 16,
        ),
        bodyMedium: TextStyle(
          color: DnColors.textSecondary,
          fontSize: 14,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: DnColors.action,
          foregroundColor: DnColors.onAction,
          disabledBackgroundColor: DnColors.surfaceRaised,
          disabledForegroundColor: DnColors.textSecondary,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(DnRadius.button),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: DnColors.textSecondary),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: DnColors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DnRadius.button),
          borderSide: const BorderSide(color: DnColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DnRadius.button),
          borderSide: const BorderSide(color: DnColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(DnRadius.button),
          borderSide: const BorderSide(color: DnColors.textPrimary, width: 1.5),
        ),
        labelStyle: const TextStyle(color: DnColors.textSecondary),
        hintStyle: const TextStyle(color: DnColors.textSecondary),
      ),
    );
  }

  static const Color primaryGreen = DnColors.success;
  static const Color primaryRed = DnColors.danger;
  static const Color primaryGrey = DnColors.textSecondary;
}