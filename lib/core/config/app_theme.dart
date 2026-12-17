import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// Tokens de color del tema oscuro (diseño Stitch actualizado).
class AppColors {
  AppColors._();

  static const Color primary = Color(0xFF2563EB);
  static const Color primaryHover = Color(0xFF1D4ED8);
  static const Color link = Color(0xFF60A5FA);
  static const Color onPrimary = Color(0xFFFFFFFF);

  static const Color surfaceHeader = Color(0xFF0F1629);
  static const Color surface = Color(0xFF141E33);
  static const Color surfaceContainer = Color(0xFF192235);
  static const Color surfaceInput = Color(0xFF1E2A44);
  static const Color outline = Color(0xFF2A3A5C);

  static const Color onSurface = Color(0xFFFFFFFF);
  static const Color onSurfaceSecondary = Color(0xFF8899BB);
  static const Color onSurfaceTertiary = Color(0xFFB8C4DD);

  static const Color success = Color(0xFF22C55E);
  static const Color warning = Color(0xFFF59E0B);
  static const Color danger = Color(0xFFEF4444);

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primary, primaryHover],
  );
}

/// Espaciado del sistema de diseño.
class AppSpacing {
  AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double fieldGap = 10;
  static const double md = 12;
  static const double cardSm = 14;
  static const double card = 20.0;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

/// Radios de borde.
class AppRadius {
  AppRadius._();

  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double full = 999;
}

/// Sombras del diseño.
class AppShadows {
  AppShadows._();

  /// Sombra del bottom nav: 0px 12px 28px rgba(0,0,0,0.45).
  static const List<BoxShadow> nav = [
    BoxShadow(color: Color(0x73000000), blurRadius: 28, offset: Offset(0, 12)),
  ];

  /// Sombra de la píldora activa: 0px 4px 14px rgba(37,99,235,0.35).
  static const List<BoxShadow> activePill = [
    BoxShadow(color: Color(0x592599EB), blurRadius: 14, offset: Offset(0, 4)),
  ];
}

/// Tema global de la aplicación (Material 3 oscuro).
class AppTheme {
  AppTheme._();

  /// Duración de la animación del nav píldora: 260 ms cubic-bezier(0.22, 1, 0.36, 1).
  ///
  /// Es el valor real con el que se construyó el widget según el diseño
  /// Stitch (`_PillItem` en `expanding_pill_nav.dart`, que referencia esta
  /// constante como única fuente de verdad). Fix H-05: antes esta constante
  /// decía 280 ms pero nadie la usaba (muerta) mientras el widget animaba a
  /// sus 260 ms privados.
  static const Duration pillAnimation = Duration(milliseconds: 260);
  static const Curve pillCurve = Cubic(0.22, 1, 0.36, 1);

  static TextTheme _textTheme() {
    return GoogleFonts.plusJakartaSansTextTheme(
      const TextTheme(
        displayLarge: TextStyle(
            fontSize: 40,
            fontWeight: FontWeight.w800,
            color: AppColors.onSurface),
        displayMedium: TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.w800,
            color: AppColors.onSurface),
        displaySmall: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: AppColors.onSurface),
        headlineMedium: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: AppColors.onSurface),
        headlineSmall: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.onSurface),
        titleLarge: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.onSurface),
        titleMedium: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppColors.onSurface),
        titleSmall: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.onSurface),
        bodyLarge: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w400,
            color: AppColors.onSurfaceTertiary),
        bodyMedium: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w400,
            color: AppColors.onSurfaceTertiary),
        bodySmall: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w400,
            color: AppColors.onSurfaceSecondary),
        labelLarge: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.onSurface),
        labelMedium: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: AppColors.onSurfaceSecondary),
        labelSmall: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: AppColors.onSurfaceSecondary),
      ),
    );
  }

  static ThemeData get darkTheme {
    final text = _textTheme();

    const scheme = ColorScheme.dark(
      primary: AppColors.primary,
      onPrimary: Colors.white,
      secondary: AppColors.link,
      onSecondary: Colors.white,
      error: AppColors.danger,
      onError: Colors.white,
      surface: AppColors.surface,
      onSurface: AppColors.onSurface,
      surfaceContainerHighest: AppColors.surfaceContainer,
      onSurfaceVariant: AppColors.onSurfaceSecondary,
      outline: AppColors.outline,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.surface,
      textTheme: text,
      splashColor: AppColors.primary.withOpacity(0.08),
      highlightColor: AppColors.primary.withOpacity(0.05),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.surfaceHeader,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: const IconThemeData(color: AppColors.onSurface),
        actionsIconTheme: const IconThemeData(color: AppColors.onSurface),
        titleTextStyle: text.titleLarge,
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: AppColors.surfaceHeader,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surfaceInput,
        hintStyle:
            text.bodyMedium?.copyWith(color: AppColors.onSurfaceSecondary),
        labelStyle:
            text.bodyMedium?.copyWith(color: AppColors.onSurfaceSecondary),
        errorStyle: text.bodySmall?.copyWith(color: AppColors.danger),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.danger, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppColors.surfaceInput,
          disabledForegroundColor: AppColors.onSurfaceSecondary,
          elevation: 0,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.md)),
          textStyle: text.titleSmall,
          minimumSize: const Size.fromHeight(52),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.link,
          side: const BorderSide(color: AppColors.outline),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.md)),
          textStyle: text.titleSmall,
          minimumSize: const Size.fromHeight(48),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
            foregroundColor: AppColors.link, textStyle: text.titleSmall),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.surfaceHeader,
        contentTextStyle: text.bodyMedium?.copyWith(color: AppColors.onSurface),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surfaceContainer,
        modalBackgroundColor: AppColors.surfaceContainer,
        shape: RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
        ),
      ),
      dividerTheme: const DividerThemeData(
          color: AppColors.outline, thickness: 1, space: 1),
      progressIndicatorTheme:
          const ProgressIndicatorThemeData(color: AppColors.primary),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.primary
              : Colors.transparent,
        ),
        side: const BorderSide(color: AppColors.outline),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Colors.white
              : AppColors.onSurfaceSecondary,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.primary
              : AppColors.surfaceInput,
        ),
      ),
    );
  }
}
