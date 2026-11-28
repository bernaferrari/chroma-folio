import 'dart:math' as math;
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

double _hueFromRgb(double red, double green, double blue, double delta) {
  if (delta == 0) return 0;
  final max = math.max(red, math.max(green, blue));
  final hue = max == red
      ? 60.0 * (((green - blue) / delta) % 6.0)
      : max == green
      ? 60.0 * ((blue - red) / delta + 2.0)
      : 60.0 * ((red - green) / delta + 4.0);
  return ((hue % 360.0) + 360.0) % 360.0;
}

/// Converts sRGB to HSL without rounding the channels to 8 bits.
HSLColor hslFromColor(Color color) {
  final red = color.r.clamp(0.0, 1.0);
  final green = color.g.clamp(0.0, 1.0);
  final blue = color.b.clamp(0.0, 1.0);
  final max = math.max(red, math.max(green, blue));
  final min = math.min(red, math.min(green, blue));
  final delta = max - min;
  final lightness = (max + min) / 2.0;
  final saturation = delta == 0
      ? 0.0
      : (delta / (1.0 - (2.0 * lightness - 1.0).abs())).clamp(0.0, 1.0);
  return HSLColor.fromAHSL(
    1,
    _hueFromRgb(red, green, blue, delta),
    saturation.toDouble(),
    lightness,
  );
}

/// Converts sRGB to HSV without rounding the channels to 8 bits.
HSVColor hsvFromColor(Color color) {
  final red = color.r.clamp(0.0, 1.0);
  final green = color.g.clamp(0.0, 1.0);
  final blue = color.b.clamp(0.0, 1.0);
  final max = math.max(red, math.max(green, blue));
  final min = math.min(red, math.min(green, blue));
  final delta = max - min;
  return HSVColor.fromAHSV(
    1,
    _hueFromRgb(red, green, blue, delta),
    max == 0 ? 0.0 : delta / max,
    max,
  );
}

/// Converts HSL to sRGB without rounding the channels to 8 bits.
Color hslToColor(HSLColor color) {
  final hue = ((color.hue % 360.0) + 360.0) % 360.0;
  final chroma = (1.0 - (2.0 * color.lightness - 1.0).abs()) * color.saturation;
  final secondary = chroma * (1.0 - (((hue / 60.0) % 2.0) - 1.0).abs());
  final match = color.lightness - chroma / 2.0;
  final (red, green, blue) = switch (hue) {
    < 60.0 => (chroma, secondary, 0.0),
    < 120.0 => (secondary, chroma, 0.0),
    < 180.0 => (0.0, chroma, secondary),
    < 240.0 => (0.0, secondary, chroma),
    < 300.0 => (secondary, 0.0, chroma),
    _ => (chroma, 0.0, secondary),
  };
  double channel(double value) => (value + match).clamp(0.0, 1.0).toDouble();
  return Color.from(
    alpha: color.alpha,
    red: channel(red),
    green: channel(green),
    blue: channel(blue),
  );
}

/// Converts HSV to sRGB without rounding the channels to 8 bits.
Color hsvToColor(HSVColor color) {
  final hue = ((color.hue % 360.0) + 360.0) % 360.0;
  final chroma = color.saturation * color.value;
  final secondary = chroma * (1.0 - (((hue / 60.0) % 2.0) - 1.0).abs());
  final match = color.value - chroma;
  final (red, green, blue) = switch (hue) {
    < 60.0 => (chroma, secondary, 0.0),
    < 120.0 => (secondary, chroma, 0.0),
    < 180.0 => (0.0, chroma, secondary),
    < 240.0 => (0.0, secondary, chroma),
    < 300.0 => (secondary, 0.0, chroma),
    _ => (chroma, 0.0, secondary),
  };
  double channel(double value) => (value + match).clamp(0.0, 1.0).toDouble();
  return Color.from(
    alpha: color.alpha,
    red: channel(red),
    green: channel(green),
    blue: channel(blue),
  );
}
