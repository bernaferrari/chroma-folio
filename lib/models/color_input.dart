import 'dart:ui' show ColorSpace;

import 'package:hsluv/hsluvcolor.dart';
import 'package:material_color_utilities/material_color_utilities.dart';
import 'package:material_ui/material_ui.dart';

import 'color_conversions.dart';
import 'oklch_color.dart';

const _number = r'[+-]?(?:\d+(?:\.\d+)?|\.\d+)(?:[eE][+-]?\d+)?';
const _separator = r'(?:\s*,\s*|\s+)';

double? _parseNumber(String? source) =>
    source == null ? null : double.tryParse(source);

/// Parses hex, `rgb()`, `oklch()`, `hct()`, `hsl()`, `hsluv()`, or
/// `color(display-p3 ...)` input. Returns null instead of throwing while the
/// input is still incomplete or malformed.
Color? parseColorInput(String raw) {
  final input = raw.trim();
  if (input.isEmpty) return null;

  var hex = input.startsWith('#') ? input.substring(1) : input;
  if (RegExp(r'^[0-9a-fA-F]{3}$').hasMatch(hex)) {
    hex = hex.split('').map((c) => '$c$c').join();
  }
  if (RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(hex)) {
    return Color(int.parse('FF$hex', radix: 16));
  }

  final rgbMatch = RegExp(
    r'^rgb\s*\(\s*(\d{1,3})\s*[,\s]\s*(\d{1,3})\s*[,\s]\s*(\d{1,3})\s*\)$',
    caseSensitive: false,
  ).firstMatch(input);
  if (rgbMatch != null) {
    final r = int.tryParse(rgbMatch.group(1)!)?.clamp(0, 255);
    final g = int.tryParse(rgbMatch.group(2)!)?.clamp(0, 255);
    final b = int.tryParse(rgbMatch.group(3)!)?.clamp(0, 255);
    if (r == null || g == null || b == null) return null;
    return Color.fromARGB(255, r, g, b);
  }

  final oklchMatch = RegExp(
    '^oklch\\s*\\(\\s*($_number)(%?)$_separator($_number)$_separator($_number)(?:deg)?\\s*\\)\$',
    caseSensitive: false,
  ).firstMatch(input);
  if (oklchMatch != null) {
    var l = _parseNumber(oklchMatch.group(1));
    final c = _parseNumber(oklchMatch.group(3));
    final h = _parseNumber(oklchMatch.group(4));
    if (l == null || c == null || h == null) return null;
    if (oklchMatch.group(2)!.isEmpty && l <= 1.0) l *= 100.0;
    return OklchColor(
      lightness: l.clamp(0.0, 100.0),
      chroma: c.clamp(0.0, 0.5),
      hue: normalizeHue(h),
    ).toColor();
  }

  final hctMatch = RegExp(
    '^hct\\s*\\(\\s*($_number)(?:deg)?$_separator($_number)$_separator($_number)\\s*\\)\$',
    caseSensitive: false,
  ).firstMatch(input);
  if (hctMatch != null) {
    final h = _parseNumber(hctMatch.group(1));
    final c = _parseNumber(hctMatch.group(2));
    final t = _parseNumber(hctMatch.group(3));
    if (h == null || c == null || t == null) return null;
    return Color(
      Hct.from(
        normalizeHue(h),
        c.clamp(0.0, 150.0),
        t.clamp(0.0, 100.0),
      ).toInt(),
    );
  }

  final hslMatch = RegExp(
    '^hsl\\s*\\(\\s*($_number)(?:deg)?$_separator($_number)%$_separator($_number)%\\s*\\)\$',
    caseSensitive: false,
  ).firstMatch(input);
  if (hslMatch != null) {
    final h = _parseNumber(hslMatch.group(1));
    final s = _parseNumber(hslMatch.group(2));
    final l = _parseNumber(hslMatch.group(3));
    if (h == null || s == null || l == null) return null;
    return hslToColor(
      HSLColor.fromAHSL(
        1,
        normalizeHue(h),
        s.clamp(0.0, 100.0) / 100.0,
        l.clamp(0.0, 100.0) / 100.0,
      ),
    );
  }

  final hsluvMatch = RegExp(
    '^hsluv\\s*\\(\\s*($_number)(?:deg)?$_separator($_number)%$_separator($_number)%\\s*\\)\$',
    caseSensitive: false,
  ).firstMatch(input);
  if (hsluvMatch != null) {
    final h = _parseNumber(hsluvMatch.group(1));
    final s = _parseNumber(hsluvMatch.group(2));
    final l = _parseNumber(hsluvMatch.group(3));
    if (h == null || s == null || l == null) return null;
    return hsluvToColor(
      HSLuvColor.fromHSL(
        normalizeHue(h),
        s.clamp(0.0, 100.0).toDouble(),
        l.clamp(0.0, 100.0).toDouble(),
      ),
    );
  }

  final p3Match = RegExp(
    '^color\\s*\\(\\s*display-p3\\s+($_number)(%?)\\s+($_number)(%?)\\s+($_number)(%?)\\s*\\)\$',
    caseSensitive: false,
  ).firstMatch(input);
  if (p3Match != null) {
    double? channel(int valueGroup, int percentGroup) {
      final value = _parseNumber(p3Match.group(valueGroup));
      if (value == null) return null;
      final scaled = p3Match.group(percentGroup)!.isNotEmpty
          ? value / 100.0
          : value;
      return scaled.clamp(0.0, 1.0).toDouble();
    }

    final r = channel(1, 2);
    final g = channel(3, 4);
    final b = channel(5, 6);
    if (r == null || g == null || b == null) return null;
    return Color.from(
      alpha: 1,
      red: r,
      green: g,
      blue: b,
      colorSpace: ColorSpace.displayP3,
    );
  }

  return null;
}
