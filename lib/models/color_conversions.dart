import 'package:chroma_folio_core/cylindrical.dart';

import 'dart:ui' as ui;

import 'package:hsluv/hsluv.dart';
import 'package:hsluv/hsluvcolor.dart';
import 'package:material_ui/material_ui.dart';

/// Returns [hue] as an angle in `[0, 360)`.
double normalizeHue(double hue) => ((hue % 360.0) + 360.0) % 360.0;

/// Uppercase sRGB `#RRGGBB` hex string for [color].
String colorToHex(Color color) {
  final srgb = color.withValues(colorSpace: ui.ColorSpace.sRGB);
  String channel(double value) =>
      (value * 255.0).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
  return '#${channel(srgb.r)}${channel(srgb.g)}${channel(srgb.b)}'
      .toUpperCase();
}

/// Converts sRGB to HSLuv without rounding the editable channels.
HSLuvColor hsluvFromColor(Color color) {
  final channels = Hsluv.rgbToHsluv([
    color.r.clamp(0.0, 1.0),
    color.g.clamp(0.0, 1.0),
    color.b.clamp(0.0, 1.0),
  ]);
  return HSLuvColor.fromHSL(
    channels[0].clamp(0.0, 360.0),
    channels[1].clamp(0.0, 100.0),
    channels[2].clamp(0.0, 100.0),
  );
}

/// Converts HSLuv to sRGB without rounding the channels to 8 bits.
Color hsluvToColor(HSLuvColor color) {
  final rgb = Hsluv.hsluvToRgb([color.hue, color.saturation, color.lightness]);
  double channel(double value) => value.clamp(0.0, 1.0).toDouble();
  return Color.from(
    alpha: 1,
    red: channel(rgb[0]),
    green: channel(rgb[1]),
    blue: channel(rgb[2]),
  );
}

HSLColor hslFromColor(Color color) {
  final (h, s, l) = hslFromRgb(color.r, color.g, color.b);
  return HSLColor.fromAHSL(1, h, s, l);
}

HSVColor hsvFromColor(Color color) {
  final (h, s, v) = hsvFromRgb(color.r, color.g, color.b);
  return HSVColor.fromAHSV(1, h, s, v);
}

Color hslToColor(HSLColor color) {
  final (r, g, b) = hslToRgb(color.hue, color.saturation, color.lightness);
  return Color.from(alpha: color.alpha, red: r, green: g, blue: b);
}

Color hsvToColor(HSVColor color) {
  final (r, g, b) = hsvToRgb(color.hue, color.saturation, color.value);
  return Color.from(alpha: color.alpha, red: r, green: g, blue: b);
}
