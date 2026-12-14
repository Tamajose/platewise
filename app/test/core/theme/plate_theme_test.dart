import 'package:flutter/painting.dart';

import 'dart:ui' show Brightness;

import 'package:flutter_test/flutter_test.dart';
import 'package:platewise/core/theme/plate_theme.dart';

double _contrast(Color a, Color b) {
  final hi = a.computeLuminance() > b.computeLuminance() ? a : b;
  final lo = identical(hi, a) ? b : a;
  return (hi.computeLuminance() + 0.05) / (lo.computeLuminance() + 0.05);
}

void main() {
  test('text and surface pairs meet WCAG AA (4.5:1)', () {
    const white = Color(0xFFFFFFFF);
    final pairs = <String, (Color, Color)>{
      'ink on canvas': (PlateColors.ink, PlateColors.canvas),
      'terracotta on canvas': (PlateColors.terracotta, PlateColors.canvas),
      'terracotta on surface': (PlateColors.terracotta, PlateColors.surface),
      'terracotta on card': (PlateColors.terracotta, PlateColors.card),
      'ink on card': (PlateColors.ink, PlateColors.card),
      'muted on card': (PlateColors.muted, PlateColors.card),
      'forest on card': (PlateColors.forest, PlateColors.card),
      'ink on surface': (PlateColors.ink, PlateColors.surface),
      'muted on canvas': (PlateColors.muted, PlateColors.canvas),
      'muted on surface': (PlateColors.muted, PlateColors.surface),
      'forest on sage': (PlateColors.forest, PlateColors.sage),
      'white on forest': (white, PlateColors.forest),
      'white on deep': (white, PlateColors.deep),
      'lime on deep': (PlateColors.lime, PlateColors.deep),
      'blue on water': (PlateColors.blue, PlateColors.water),
      'amber ink on amber': (PlateColors.amberInk, PlateColors.amber),
      'red on white': (PlateColors.red, white),
      'red on surface': (PlateColors.red, PlateColors.surface),
      'red on card': (PlateColors.red, PlateColors.card),
    };
    pairs.forEach((name, pair) {
      expect(
        _contrast(pair.$1, pair.$2),
        greaterThanOrEqualTo(4.5),
        reason: name,
      );
    });
  });

  test('the burn orange is clear enough for large numbers and the ring', () {
    // Large text and graphics need 3:1.
    for (final (name, fg, bg) in [
      ('light on canvas', PlatePalette.light.burn, PlateColors.canvas),
      ('light on surface', PlatePalette.light.burn, PlateColors.surface),
      ('dark on canvas', PlatePalette.dark.burn, PlatePalette.dark.canvas),
    ]) {
      expect(_contrast(fg, bg), greaterThanOrEqualTo(3), reason: name);
    }
  });

  test('theme uses the neutral canvas and one sans family for every style', () {
    final theme = plateTheme();
    expect(theme.scaffoldBackgroundColor, PlateColors.canvas);
    expect(theme.textTheme.headlineLarge?.fontFamily, 'Inter');
    expect(theme.textTheme.headlineMedium?.fontFamily, 'Inter');
    expect(
      plateTheme(bangla: true).textTheme.headlineMedium?.fontFamily,
      'NotoSansBengali',
    );
    expect(theme.textTheme.bodyMedium?.fontFamily, 'Inter');
    expect(theme.textTheme.bodyMedium?.fontFamilyFallback, ['NotoSansBengali']);
    expect(plateTheme(bangla: true).textTheme.bodyMedium?.fontFamilyFallback, [
      'Inter',
    ]);
  });

  test('the dark palette meets WCAG AA (4.5:1) for its text pairs', () {
    const d = PlatePalette.dark;
    final pairs = <String, (Color, Color)>{
      'ink on canvas': (d.ink, d.canvas),
      'ink on surface': (d.ink, d.surface),
      'ink on card': (d.ink, d.card),
      'muted on card': (d.muted, d.card),
      'forest on card': (d.forest, d.card),
      'terracotta on card': (d.terracotta, d.card),
      'muted on canvas': (d.muted, d.canvas),
      'muted on surface': (d.muted, d.surface),
      'forest on surface': (d.forest, d.surface),
      'forest on sage': (d.forest, d.sage),
      'onForest on forest': (d.onForest, d.forest),
      'blue on water': (d.blue, d.water),
      'amber ink on amber': (d.amberInk, d.amber),
      'red on surface': (d.red, d.surface),
      'terracotta on canvas': (d.terracotta, d.canvas),
      'terracotta on surface': (d.terracotta, d.surface),
      'ink on deep': (d.ink, d.deep),
    };
    pairs.forEach((name, pair) {
      expect(
        _contrast(pair.$1, pair.$2),
        greaterThanOrEqualTo(4.5),
        reason: name,
      );
    });
  });

  test('dark theme uses the dark canvas and carries the palette', () {
    final theme = plateTheme(dark: true);
    expect(theme.brightness, Brightness.dark);
    expect(theme.scaffoldBackgroundColor, PlatePalette.dark.canvas);
    expect(theme.extension<PlatePalette>(), PlatePalette.dark);
  });
}
