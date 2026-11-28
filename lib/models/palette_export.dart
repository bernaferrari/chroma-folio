import 'dart:ui' show ColorSpace;

import 'color_conversions.dart';
import 'studio_color.dart';

/// A comma-separated list of uppercase hex colors.
String paletteHexList(List<StudioColor> palette) =>
    palette.map((color) => color.hex).join(', ');

/// CSS custom properties, either as OKLCH or Display P3 color functions.
String paletteCssVariables(
  List<StudioColor> palette, {
  required bool displayP3,
}) {
  String format(StudioColor swatch) {
    if (!displayP3) return swatch.oklchDisplay;
    final p3 = swatch.color.withValues(colorSpace: ColorSpace.displayP3);
    final components = [
      p3.r,
      p3.g,
      p3.b,
    ].map((component) => component.clamp(0, 1).toStringAsFixed(6)).join(' ');
    return 'color(display-p3 $components)';
  }

  final lines = [
    for (int i = 0; i < palette.length; i++)
      '  --color-${i + 1}: ${format(palette[i])};',
  ].join('\n');
  return ':root {\n$lines\n}';
}

/// A Flutter `Color` list for pasting into Dart code.
String paletteFlutterList(List<StudioColor> palette) {
  final entries = [
    for (final color in palette) '  Color(0xFF${color.hex.substring(1)}),',
  ].join('\n');
  return 'const palette = <Color>[\n$entries\n];';
}

/// A Tailwind color scale keyed by its numeric tokens.
String tailwindScale(
  List<({int token, dynamic color, double lightness})> ramp,
) {
  final entries = [
    for (final stop in ramp) "  '${stop.token}': '${colorToHex(stop.color)}',",
  ].join('\n');
  return 'primary: {\n$entries\n}';
}
