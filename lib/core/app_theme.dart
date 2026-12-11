import 'package:flutter/material.dart';

enum AppThemeId { light, mist, warm, dark }

class AppPalette {
  const AppPalette({
    required this.id,
    required this.brightness,
    required this.background,
    required this.surface,
    required this.surfaceHigh,
    required this.border,
    required this.onSurface,
  });

  final AppThemeId id;
  final Brightness brightness;
  final Color background;
  final Color surface;
  final Color surfaceHigh;
  final Color border;
  final Color onSurface;
}

class AppTheme {
  static const brand = Color(0xFFD3223F);
  static const positive = Color(0xFF28B477);
  static const warning = Color(0xFFF1A33C);

  static const _palettes = <AppThemeId, AppPalette>{
    AppThemeId.light: AppPalette(
      id: AppThemeId.light,
      brightness: Brightness.light,
      background: Color(0xFFF3F6FA),
      surface: Color(0xFFFFFFFF),
      surfaceHigh: Color(0xFFE9EEF6),
      border: Color(0xFFD2DBE8),
      onSurface: Color(0xFF151B24),
    ),
    AppThemeId.mist: AppPalette(
      id: AppThemeId.mist,
      brightness: Brightness.light,
      background: Color(0xFFEDF5FC),
      surface: Color(0xFFF8FBFF),
      surfaceHigh: Color(0xFFDFEAF7),
      border: Color(0xFFC6D7EA),
      onSurface: Color(0xFF172230),
    ),
    AppThemeId.warm: AppPalette(
      id: AppThemeId.warm,
      brightness: Brightness.light,
      background: Color(0xFFFAF3E9),
      surface: Color(0xFFFFFDF9),
      surfaceHigh: Color(0xFFF1E3D2),
      border: Color(0xFFDDCCB8),
      onSurface: Color(0xFF261C14),
    ),
    AppThemeId.dark: AppPalette(
      id: AppThemeId.dark,
      brightness: Brightness.dark,
      background: Color(0xFF101319),
      surface: Color(0xFF181D26),
      surfaceHigh: Color(0xFF222934),
      border: Color(0xFF2D3542),
      onSurface: Color(0xFFF4F6FA),
    ),
  };

  static AppThemeId _activeId = AppThemeId.light;
  static AppPalette _activePalette = _palettes[AppThemeId.light]!;

  static AppThemeId get activeId => _activeId;
  static AppPalette get palette => _activePalette;
  static Color get background => _activePalette.background;
  static Color get surface => _activePalette.surface;
  static Color get surfaceHigh => _activePalette.surfaceHigh;
  static Color get border => _activePalette.border;

  static AppThemeId parse(String? value) {
    return AppThemeId.values.firstWhere(
      (item) => item.name == value,
      orElse: () => AppThemeId.light,
    );
  }

  static AppPalette paletteFor(AppThemeId id) => _palettes[id]!;

  static void select(AppThemeId id) {
    _activeId = id;
    _activePalette = paletteFor(id);
  }

  static ThemeData build(AppThemeId id) {
    final palette = paletteFor(id);
    final scheme =
        ColorScheme.fromSeed(
          seedColor: brand,
          brightness: palette.brightness,
          surface: palette.surface,
        ).copyWith(
          primary: brand,
          secondary: positive,
          tertiary: warning,
          surface: palette.surface,
          surfaceContainer: palette.surfaceHigh,
          surfaceContainerHigh: palette.surfaceHigh,
          outlineVariant: palette.border,
          onSurface: palette.onSurface,
        );
    return ThemeData(
      useMaterial3: true,
      brightness: palette.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: palette.background,
      canvasColor: palette.background,
      dividerColor: palette.border,
      fontFamilyFallback: const ['Microsoft YaHei', 'PingFang SC'],
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: palette.background,
        foregroundColor: palette.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: palette.surface,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: palette.surface,
        indicatorColor: brand.withValues(alpha: 0.18),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: palette.onSurface,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surfaceHigh,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: brand, width: 1.4),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: brand,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: palette.onSurface,
        contentTextStyle: TextStyle(color: palette.surface),
      ),
    );
  }

  static ThemeData get current {
    select(_activeId);
    return build(_activeId);
  }
}
