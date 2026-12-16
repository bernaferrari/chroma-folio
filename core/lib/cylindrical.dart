import 'dart:math' as math;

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
(double, double, double) hslFromRgb(double r, double g, double b) {
  final red = r.clamp(0.0, 1.0);
  final green = g.clamp(0.0, 1.0);
  final blue = b.clamp(0.0, 1.0);
  final max = math.max(red, math.max(green, blue));
  final min = math.min(red, math.min(green, blue));
  final delta = max - min;
  final lightness = (max + min) / 2.0;
  final saturation = delta == 0
      ? 0.0
      : (delta / (1.0 - (2.0 * lightness - 1.0).abs())).clamp(0.0, 1.0);
  return (
    _hueFromRgb(red, green, blue, delta),
    saturation.toDouble(),
    lightness,
  );
}

/// Converts sRGB to HSV without rounding the channels to 8 bits.
(double, double, double) hsvFromRgb(double r, double g, double b) {
  final red = r.clamp(0.0, 1.0);
  final green = g.clamp(0.0, 1.0);
  final blue = b.clamp(0.0, 1.0);
  final max = math.max(red, math.max(green, blue));
  final min = math.min(red, math.min(green, blue));
  final delta = max - min;
  return (
    _hueFromRgb(red, green, blue, delta),
    max == 0 ? 0.0 : delta / max,
    max,
  );
}

/// Converts HSL to sRGB without rounding the channels to 8 bits.
(double, double, double) hslToRgb(
  double angle,
  double saturation,
  double lightness,
) {
  final hue = ((angle % 360.0) + 360.0) % 360.0;
  final chroma = (1.0 - (2.0 * lightness - 1.0).abs()) * saturation;
  final secondary = chroma * (1.0 - (((hue / 60.0) % 2.0) - 1.0).abs());
  final match = lightness - chroma / 2.0;
  final (red, green, blue) = switch (hue) {
    < 60.0 => (chroma, secondary, 0.0),
    < 120.0 => (secondary, chroma, 0.0),
    < 180.0 => (0.0, chroma, secondary),
    < 240.0 => (0.0, secondary, chroma),
    < 300.0 => (secondary, 0.0, chroma),
    _ => (chroma, 0.0, secondary),
  };
  double channel(double value) => (value + match).clamp(0.0, 1.0).toDouble();
  return (channel(red), channel(green), channel(blue));
}

/// Converts HSV to sRGB without rounding the channels to 8 bits.
(double, double, double) hsvToRgb(
  double angle,
  double saturation,
  double value,
) {
  final hue = ((angle % 360.0) + 360.0) % 360.0;
  final chroma = saturation * value;
  final secondary = chroma * (1.0 - (((hue / 60.0) % 2.0) - 1.0).abs());
  final match = value - chroma;
  final (red, green, blue) = switch (hue) {
    < 60.0 => (chroma, secondary, 0.0),
    < 120.0 => (secondary, chroma, 0.0),
    < 180.0 => (0.0, chroma, secondary),
    < 240.0 => (0.0, secondary, chroma),
    < 300.0 => (secondary, 0.0, chroma),
    _ => (chroma, 0.0, secondary),
  };
  double channel(double value) => (value + match).clamp(0.0, 1.0).toDouble();
  return (channel(red), channel(green), channel(blue));
}
