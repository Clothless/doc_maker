import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Brand color tokens for DocMaker.
class DocMakerColors {
  const DocMakerColors._();

  /// Deep midnight ink used for splash, icon backdrop, and dark surfaces.
  static const Color midnightInk = Color(0xFF0F172A);

  /// Elevated slate surface for dark mode cards and bars.
  static const Color deepSlate = Color(0xFF1E293B);

  /// Primary brand teal for light mode actions and highlights.
  static const Color scanTeal = Color(0xFF0D9488);

  /// Bright scanner laser mint used in dark mode and live scanner frame.
  static const Color laserMint = Color(0xFF14B8A6);

  /// Soft luminous mint for scan brackets and glow accents.
  static const Color laserGlow = Color(0xFF2DD4BF);

  /// Crisp light paper background.
  static const Color crispPaper = Color(0xFFF8FAFC);

  /// Coral accent for PDF badges and destructive actions.
  static const Color pdfCoral = Color(0xFFDC2626);
}

/// Material 3 light and dark themes and system bar styles for DocMaker.
class DocMakerTheme {
  const DocMakerTheme._();

  /// Edge-to-edge system bar style for light theme surfaces.
  static const SystemUiOverlayStyle lightOverlayStyle = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    statusBarBrightness: Brightness.light,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.dark,
    systemNavigationBarContrastEnforced: false,
  );

  /// Edge-to-edge system bar style for dark theme surfaces.
  static const SystemUiOverlayStyle darkOverlayStyle = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.light,
    systemNavigationBarContrastEnforced: false,
  );

  /// Light Material 3 theme.
  static ThemeData get light {
    final base = ColorScheme.fromSeed(
      seedColor: DocMakerColors.scanTeal,
      brightness: Brightness.light,
    );
    final scheme = base.copyWith(
      primary: DocMakerColors.scanTeal,
      surface: DocMakerColors.crispPaper,
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: Colors.white,
      surfaceContainer: const Color(0xFFF1F5F9),
      surfaceContainerHigh: const Color(0xFFE2E8F0),
    );
    return _buildTheme(scheme);
  }

  /// Dark Material 3 theme.
  static ThemeData get dark {
    final base = ColorScheme.fromSeed(
      seedColor: DocMakerColors.laserMint,
      brightness: Brightness.dark,
    );
    final scheme = base.copyWith(
      primary: DocMakerColors.laserMint,
      surface: DocMakerColors.midnightInk,
      surfaceContainerLowest: const Color(0xFF090E1A),
      surfaceContainerLow: DocMakerColors.deepSlate,
      surfaceContainer: const Color(0xFF263348),
      surfaceContainerHigh: const Color(0xFF334155),
    );
    return _buildTheme(scheme);
  }

  static ThemeData _buildTheme(ColorScheme scheme) {
    final isDark = scheme.brightness == Brightness.dark;
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 1,
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        systemOverlayStyle: isDark ? darkOverlayStyle : lightOverlayStyle,
        titleTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardTheme(
        elevation: 0,
        color: scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.outlineVariant.withAlpha(130)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        indicatorColor: scheme.primary.withAlpha(isDark ? 55 : 32),
        elevation: 0,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surfaceContainer,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.primary, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 50),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 15,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 50),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 15,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
