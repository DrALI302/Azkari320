import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  static const primaryGreen = Color(0xFF1B5E20);
  static const primaryGreenLight = Color(0xFF2E7D32);
  static const accentGreen = Color(0xFF4CAF50);
  static const softGreen = Color(0xFFE8F5E9);
  static const gold = Color(0xFFD4AF37);
  static const darkBackground = Color(0xFF0D1F12);
  static const darkSurface = Color(0xFF152719);
  static const darkCard = Color(0xFF1E3324);
}

class AppTheme {
  static TextTheme _arabicTextTheme(TextTheme base, double fontSize) {
    return base.copyWith(
      displayLarge: GoogleFonts.amiri(
        textStyle: base.displayLarge,
        fontWeight: FontWeight.bold,
      ),
      displayMedium: GoogleFonts.amiri(textStyle: base.displayMedium),
      displaySmall: GoogleFonts.amiri(textStyle: base.displaySmall),
      headlineLarge: GoogleFonts.amiri(
        textStyle: base.headlineLarge,
        fontWeight: FontWeight.bold,
      ),
      headlineMedium: GoogleFonts.amiri(textStyle: base.headlineMedium),
      headlineSmall: GoogleFonts.amiri(textStyle: base.headlineSmall),
      titleLarge: GoogleFonts.amiri(
        textStyle: base.titleLarge,
        fontWeight: FontWeight.w700,
      ),
      titleMedium: GoogleFonts.amiri(textStyle: base.titleMedium),
      titleSmall: GoogleFonts.amiri(textStyle: base.titleSmall),
      bodyLarge: GoogleFonts.amiri(
        textStyle: base.bodyLarge,
        fontSize: fontSize,
        height: 1.8,
      ),
      bodyMedium: GoogleFonts.amiri(
        textStyle: base.bodyMedium,
        fontSize: fontSize - 2,
        height: 1.7,
      ),
      bodySmall: GoogleFonts.amiri(textStyle: base.bodySmall),
      labelLarge: GoogleFonts.cairo(textStyle: base.labelLarge),
      labelMedium: GoogleFonts.cairo(textStyle: base.labelMedium),
      labelSmall: GoogleFonts.cairo(textStyle: base.labelSmall),
    );
  }

  static ThemeData light({double fontSize = 18}) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.primaryGreen,
      brightness: Brightness.light,
      primary: AppColors.primaryGreen,
      secondary: AppColors.accentGreen,
      surface: Colors.white,
      surfaceContainerHighest: AppColors.softGreen,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      brightness: Brightness.light,
      scaffoldBackgroundColor: const Color(0xFFF5FAF6),
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.primaryGreen,
        foregroundColor: Colors.white,
        titleTextStyle: GoogleFonts.cairo(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        margin: EdgeInsets.zero,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.primaryGreen,
        foregroundColor: Colors.white,
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      dialogTheme: DialogThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        titleTextStyle: GoogleFonts.cairo(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: colorScheme.onSurface,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        showDragHandle: true,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.accentGreen,
        linearTrackColor: Color(0xFFC8E6C9),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ),
    );

    return base.copyWith(textTheme: _arabicTextTheme(base.textTheme, fontSize));
  }

  static ThemeData dark({double fontSize = 18}) {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.accentGreen,
      brightness: Brightness.dark,
      primary: AppColors.accentGreen,
      secondary: AppColors.gold,
      surface: AppColors.darkSurface,
      surfaceContainerHighest: AppColors.darkCard,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.darkBackground,
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.darkSurface,
        foregroundColor: Colors.white,
        titleTextStyle: GoogleFonts.cairo(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: AppColors.darkCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        margin: EdgeInsets.zero,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.accentGreen,
        foregroundColor: AppColors.darkBackground,
        elevation: 6,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.darkCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        titleTextStyle: GoogleFonts.cairo(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.darkCard,
        showDragHandle: true,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.darkCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.accentGreen,
        linearTrackColor: Color(0xFF2E4A35),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ),
    );

    return base.copyWith(textTheme: _arabicTextTheme(base.textTheme, fontSize));
  }
}
