import 'package:material_ui/material_ui.dart';

/// The brand colours in their light form. Widgets take their colours from
/// [PlatePalette] through `context.palette`, so they follow light and dark
/// mode. These constants remain for the logo, which keeps its green in both.
abstract final class PlateColors {
  static const canvas = Color(0xFFFAFAF8);

  /// Sheets, dialogs, bars and fields: the lightest layer.
  static const surface = Color(0xFFFFFFFF);

  /// Cards on the canvas: a flat tint with no outline.
  static const card = Color(0xFFF2F2EF);
  static const ink = Color(0xFF121214);
  static const muted = Color(0xFF5F5F66);
  static const line = Color(0xFFE6E6E2);
  static const forest = Color(0xFF187A50);
  static const deep = Color(0xFF12382A);
  static const sage = Color(0xFFE4F0E9);
  static const lime = Color(0xFFE0EE9C);
  static const blue = Color(0xFF23586D);
  static const water = Color(0xFFE8F3F6);
  static const amberInk = Color(0xFF714508);
  static const amber = Color(0xFFFFF2D9);
  static const red = Color(0xFF9D302B);

  /// The warm accent for emphasis: a line that needs attention, or today in a
  /// chart. Dark enough to read as text on the cream canvas.
  static const terracotta = Color(0xFFB4472B);
}

/// Every colour the interface uses, for one brightness. It is a theme
/// extension, so a widget that asks for it is rebuilt when the mode changes.
@immutable
class PlatePalette extends ThemeExtension<PlatePalette> {
  const PlatePalette({
    required this.canvas,
    required this.surface,
    required this.card,
    required this.ink,
    required this.muted,
    required this.line,
    required this.forest,
    required this.onForest,
    required this.deep,
    required this.sage,
    required this.lime,
    required this.blue,
    required this.water,
    required this.amberInk,
    required this.amber,
    required this.amberLine,
    required this.red,
    required this.terracotta,
    required this.burn,
    required this.fieldEdge,
    required this.buttonEdge,
  });

  final Color canvas, surface, card, ink, muted, line;

  /// The accent green, used for buttons, links and selected states, and the
  /// colour of text drawn on it.
  final Color forest, onForest;
  final Color deep, sage, lime, blue, water;
  final Color amberInk, amber, amberLine, red, terracotta;

  /// Orange for calories burned, apart from the green used for intake.
  final Color burn;
  final Color fieldEdge, buttonEdge;

  static const light = PlatePalette(
    canvas: PlateColors.canvas,
    surface: PlateColors.surface,
    card: PlateColors.card,
    ink: PlateColors.ink,
    muted: PlateColors.muted,
    line: PlateColors.line,
    forest: PlateColors.forest,
    onForest: Color(0xFFFFFFFF),
    deep: PlateColors.deep,
    sage: PlateColors.sage,
    lime: PlateColors.lime,
    blue: PlateColors.blue,
    water: PlateColors.water,
    amberInk: PlateColors.amberInk,
    amber: PlateColors.amber,
    amberLine: Color(0xFFE9D7AC),
    red: PlateColors.red,
    terracotta: PlateColors.terracotta,
    burn: Color(0xFFD9640A),
    fieldEdge: Color(0xFFA0B3A3),
    buttonEdge: Color(0xFFD9DFD8),
  );

  static const dark = PlatePalette(
    canvas: Color(0xFF0F1110),
    surface: Color(0xFF171A18),
    card: Color(0xFF1C201E),
    ink: Color(0xFFEDF0EE),
    muted: Color(0xFFA9B0AC),
    line: Color(0xFF2A2F2C),
    forest: Color(0xFF6FCB9E),
    onForest: Color(0xFF08180F),
    deep: Color(0xFF2A3A32),
    sage: Color(0xFF223A2E),
    lime: Color(0xFFE0EE9C),
    blue: Color(0xFF8FCBE0),
    water: Color(0xFF1B2E36),
    amberInk: Color(0xFFF1C877),
    amber: Color(0xFF3A2C10),
    amberLine: Color(0xFF5A4719),
    red: Color(0xFFF08A83),
    terracotta: Color(0xFFE9825F),
    burn: Color(0xFFFFA05C),
    fieldEdge: Color(0xFF5B6E63),
    buttonEdge: Color(0xFF3F5047),
  );

  @override
  PlatePalette copyWith() => this;

  @override
  PlatePalette lerp(ThemeExtension<PlatePalette>? other, double t) {
    if (other is! PlatePalette) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return PlatePalette(
      canvas: mix(canvas, other.canvas),
      surface: mix(surface, other.surface),
      card: mix(card, other.card),
      ink: mix(ink, other.ink),
      muted: mix(muted, other.muted),
      line: mix(line, other.line),
      forest: mix(forest, other.forest),
      onForest: mix(onForest, other.onForest),
      deep: mix(deep, other.deep),
      sage: mix(sage, other.sage),
      lime: mix(lime, other.lime),
      blue: mix(blue, other.blue),
      water: mix(water, other.water),
      amberInk: mix(amberInk, other.amberInk),
      amber: mix(amber, other.amber),
      amberLine: mix(amberLine, other.amberLine),
      red: mix(red, other.red),
      terracotta: mix(terracotta, other.terracotta),
      burn: mix(burn, other.burn),
      fieldEdge: mix(fieldEdge, other.fieldEdge),
      buttonEdge: mix(buttonEdge, other.buttonEdge),
    );
  }
}

/// The colours for the current mode.
extension PaletteContext on BuildContext {
  PlatePalette get palette =>
      Theme.of(this).extension<PlatePalette>() ?? PlatePalette.light;
}

/// The app's theme. In Bangla the Bangla font leads and lines are taller,
/// because the script is taller than Latin text. [dark] picks the dark palette.
ThemeData plateTheme({bool bangla = false, bool dark = false}) {
  final p = dark ? PlatePalette.dark : PlatePalette.light;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: PlateColors.forest,
        brightness: dark ? Brightness.dark : Brightness.light,
      ).copyWith(
        primary: p.forest,
        onPrimary: p.onForest,
        primaryContainer: p.sage,
        onPrimaryContainer: p.ink,
        surface: p.surface,
        onSurface: p.ink,
        onSurfaceVariant: p.muted,
        outline: p.muted,
        outlineVariant: p.line,
        secondary: p.blue,
        error: p.red,
      );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: bangla ? 'NotoSansBengali' : 'Inter',
    scaffoldBackgroundColor: p.canvas,
    extensions: [p],
  );
  const tabular = [FontFeature.tabularFigures()];
  // One sans family throughout. Weight and size carry the hierarchy, so the
  // same scale works in English and Bangla.
  return base.copyWith(
    textTheme: base.textTheme
        .copyWith(
          displayMedium: const TextStyle(
            fontSize: 40,
            height: 1.08,
            fontWeight: FontWeight.w700,
            letterSpacing: -1.2,
          ),
          displaySmall: const TextStyle(
            fontSize: 44,
            height: 1.05,
            fontWeight: FontWeight.w700,
            letterSpacing: -1.8,
            fontFeatures: tabular,
          ),
          headlineLarge: const TextStyle(
            fontSize: 28,
            height: 1.15,
            fontWeight: FontWeight.w700,
            letterSpacing: -.6,
          ),
          headlineMedium: const TextStyle(
            fontSize: 22,
            height: 1.2,
            fontWeight: FontWeight.w600,
            letterSpacing: -.3,
          ),
          headlineSmall: const TextStyle(
            fontSize: 22,
            height: 1.2,
            fontWeight: FontWeight.w700,
            letterSpacing: -.5,
            fontFeatures: tabular,
          ),
          titleLarge: const TextStyle(
            fontSize: 18,
            height: 1.25,
            fontWeight: FontWeight.w600,
            letterSpacing: -.25,
          ),
          titleMedium: const TextStyle(
            fontSize: 16,
            height: 1.3,
            fontWeight: FontWeight.w600,
          ),
          bodyLarge: const TextStyle(fontSize: 16, height: 1.45),
          bodyMedium: const TextStyle(fontSize: 14, height: 1.46),
          bodySmall: const TextStyle(fontSize: 12.5, height: 1.46),
          labelLarge: const TextStyle(
            fontSize: 14,
            height: 1.3,
            fontWeight: FontWeight.w600,
          ),
        )
        .apply(
          bodyColor: p.ink,
          displayColor: p.ink,
          // Set on every style: the styles above replace the theme's own, so
          // without this the bundled fonts would never be used.
          fontFamily: bangla ? 'NotoSansBengali' : 'Inter',
          fontFamilyFallback: bangla
              ? const ['Inter']
              : const ['NotoSansBengali'],
          heightFactor: bangla ? 1.12 : 1.0,
        ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.macOS: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.fuchsia: FadeForwardsPageTransitionsBuilder(),
      },
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 52),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 52),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        foregroundColor: p.forest,
        side: BorderSide(color: p.buttonEdge),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: p.canvas,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 18,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.deep,
      contentTextStyle: const TextStyle(color: Colors.white),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surface,
      contentPadding: const EdgeInsets.symmetric(vertical: 15, horizontal: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: p.fieldEdge),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: p.fieldEdge),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: p.forest, width: 2),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.surface,
      // The selected tab is shown by its darker icon and label, not a pill.
      indicatorColor: Colors.transparent,
      height: 70,
      elevation: 0,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected) ? p.ink : p.muted,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 12,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected) ? p.ink : p.muted,
        ),
      ),
      surfaceTintColor: Colors.transparent,
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: p.canvas,
      indicatorColor: p.card,
      indicatorShape: const StadiumBorder(),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    // Choosing between views is quiet: the picked one gets a soft tint and
    // darker text, not a coloured fill.
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: Colors.transparent,
        foregroundColor: p.muted,
        selectedBackgroundColor: p.card,
        selectedForegroundColor: p.ink,
        side: BorderSide(color: p.line),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    dividerTheme: DividerThemeData(color: p.line, space: 1),
  );
}
