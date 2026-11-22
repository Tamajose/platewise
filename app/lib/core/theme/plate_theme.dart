import 'package:material_ui/material_ui.dart';

abstract final class PlateColors {
  static const canvas = Color(0xFFF7F8F2);
  static const surface = Color(0xFFFFFFFF);
  static const ink = Color(0xFF192B23);
  static const muted = Color(0xFF4E6358);
  static const line = Color(0xFFDCE4D9);
  static const forest = Color(0xFF245C43);
  static const deep = Color(0xFF163D2D);
  static const sage = Color(0xFFE5EDE0);
  static const lime = Color(0xFFE8F39D);
  static const blue = Color(0xFF23586D);
  static const water = Color(0xFFE8F3F6);
  static const amberInk = Color(0xFF714508);
  static const amber = Color(0xFFFFF2D9);
  static const red = Color(0xFF9D302B);
}

ThemeData plateTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: PlateColors.forest).copyWith(
    primary: PlateColors.forest,
    onPrimary: Colors.white,
    primaryContainer: PlateColors.sage,
    onPrimaryContainer: PlateColors.ink,
    surface: PlateColors.surface,
    onSurface: PlateColors.ink,
    onSurfaceVariant: PlateColors.muted,
    outline: PlateColors.muted,
    outlineVariant: PlateColors.line,
    secondary: PlateColors.blue,
    error: PlateColors.red,
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Inter',
    scaffoldBackgroundColor: PlateColors.canvas,
  );
  const tabular = [FontFeature.tabularFigures()];
  return base.copyWith(
    textTheme: base.textTheme
        .copyWith(
          displaySmall: const TextStyle(
            fontSize: 43,
            height: 1.05,
            fontWeight: FontWeight.w700,
            letterSpacing: -2.3,
            fontFeatures: tabular,
          ),
          headlineLarge: const TextStyle(
            fontSize: 34,
            height: 1.12,
            fontWeight: FontWeight.w700,
            letterSpacing: -1.5,
          ),
          headlineSmall: const TextStyle(
            fontSize: 23,
            height: 1.2,
            fontWeight: FontWeight.w700,
            letterSpacing: -.6,
          ),
          titleLarge: const TextStyle(
            fontSize: 20,
            height: 1.25,
            fontWeight: FontWeight.w700,
            letterSpacing: -.35,
          ),
          titleMedium: const TextStyle(
            fontSize: 16,
            height: 1.3,
            fontWeight: FontWeight.w600,
          ),
          bodyLarge: const TextStyle(fontSize: 16, height: 1.45),
          bodyMedium: const TextStyle(fontSize: 14, height: 1.46),
          bodySmall: const TextStyle(fontSize: 12, height: 1.46),
          labelLarge: const TextStyle(
            fontSize: 14,
            height: 1.3,
            fontWeight: FontWeight.w600,
          ),
        )
        .apply(
          bodyColor: PlateColors.ink,
          displayColor: PlateColors.ink,
          fontFamilyFallback: const ['NotoSansBengali'],
        ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 50),
        padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 11),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 50),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        foregroundColor: PlateColors.forest,
        side: const BorderSide(color: Color(0xFFA0B3A3)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: PlateColors.canvas,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleSpacing: 12,
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: PlateColors.deep,
      contentTextStyle: TextStyle(color: Colors.white),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(vertical: 15, horizontal: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFA0B3A3)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFA0B3A3)),
      ),
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: PlateColors.sage,
      height: 69,
      surfaceTintColor: Colors.transparent,
    ),
    dividerTheme: const DividerThemeData(color: PlateColors.line, space: 1),
  );
}
