import 'dart:math' as math;

import 'package:equatable/equatable.dart';
import 'package:material_ui/material_ui.dart';

/// Exact Oklab / OKLCH (CSS Color 4) perceptual color model with sRGB gamut mapping.
class const OklchColor({
  /// Lightness in [0..100]%.
  required final double lightness,

  /// Raw Oklab Chroma in [0..~0.37].
  required final double chroma,

  /// Hue angle in [0..360) degrees.
  required final double hue,

  /// Share of the available chroma that was asked for, kept so it survives
  /// lightness values where no chroma is available.
  final double? relativePercent,
}) extends Equatable {
  factory fromColor(Color color) {
    final rLin = _srgbToLinear(color.r);
    final gLin = _srgbToLinear(color.g);
    final bLin = _srgbToLinear(color.b);

    final l = 0.4122214708 * rLin + 0.5363325363 * gLin + 0.0514459929 * bLin;
    final m = 0.2119034982 * rLin + 0.6806995451 * gLin + 0.1073969566 * bLin;
    final s = 0.0883024619 * rLin + 0.2817188376 * gLin + 0.6299787005 * bLin;

    final l_ = _cbrt(l);
    final m_ = _cbrt(m);
    final s_ = _cbrt(s);

    final okl = 0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_;
    final oka = 1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_;
    final okb = 0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_;

    final c = math.sqrt(oka * oka + okb * okb);
    var h = c < 1e-6 ? 0.0 : math.atan2(okb, oka) * 180.0 / math.pi;
    if (h < 0) h += 360.0;

    return OklchColor(
      lightness: (okl * 100.0).clamp(0.0, 100.0),
      chroma: c,
      hue: h % 360.0,
    );
  }

  factory fromRelative({
    required double hue,
    required double saturationPercent,
    required double lightness,
  }) {
    final normHue = ((hue % 360.0) + 360.0) % 360.0;
    final clampedL = lightness.clamp(0.0, 100.0);
    final maxC = maxChromaForLH(clampedL, normHue);
    final percent = saturationPercent.clamp(0.0, 100.0).toDouble();
    return OklchColor(
      lightness: clampedL,
      chroma: maxC * (percent / 100.0),
      hue: normHue,
      relativePercent: percent,
    );
  }

  /// Maximum in-gamut sRGB Chroma for given OKLCH (lightness %, hue deg).
  static double maxChromaForLH(double lightnessPct, double hueDeg) {
    final l = (lightnessPct / 100.0).clamp(0.0, 1.0);
    if (l <= 1e-5 || l >= 1.0 - 1e-5) return 0.0;

    final hRad = hueDeg * math.pi / 180.0;
    final cosH = math.cos(hRad);
    final sinH = math.sin(hRad);

    var low = 0.0;
    var high = 0.37;
    for (int i = 0; i < 16; i++) {
      final mid = (low + high) * 0.5;
      if (_isLinearSrgbInGamut(l, mid * cosH, mid * sinH)) {
        low = mid;
      } else {
        high = mid;
      }
    }
    return low;
  }

  double get relativeSaturationPercent {
    final kept = relativePercent;
    if (kept != null) return kept;
    final maxC = maxChromaForLH(lightness, hue);
    if (maxC <= 1e-6) return 0.0;
    return ((chroma / maxC) * 100.0).clamp(0.0, 100.0);
  }

  /// Converts to the closest sRGB [Color], preserving L and H by clamping C
  /// onto the sRGB boundary when out of gamut.
  Color toColor() {
    final l = (lightness / 100.0).clamp(0.0, 1.0);
    if (l <= 1e-5) return const Color(0xFF000000);
    if (l >= 1.0 - 1e-5) return const Color(0xFFFFFFFF);

    final hRad = hue * math.pi / 180.0;
    final cosH = math.cos(hRad);
    final sinH = math.sin(hRad);

    var c = chroma.clamp(0.0, 0.4);
    if (!_isLinearSrgbInGamut(l, c * cosH, c * sinH)) {
      var low = 0.0;
      var high = c;
      for (int i = 0; i < 16; i++) {
        final mid = (low + high) * 0.5;
        if (_isLinearSrgbInGamut(l, mid * cosH, mid * sinH)) {
          low = mid;
        } else {
          high = mid;
        }
      }
      c = low;
    }

    final rgb = _oklabToLinearSrgb(l, c * cosH, c * sinH);
    double channel(double value) =>
        _linearToSrgb(value).clamp(0.0, 1.0).toDouble();
    return Color.from(
      alpha: 1,
      red: channel(rgb[0]),
      green: channel(rgb[1]),
      blue: channel(rgb[2]),
    );
  }

  OklchColor copyWith({double? lightness, double? chroma, double? hue}) {
    return OklchColor(
      lightness: (lightness ?? this.lightness).clamp(0.0, 100.0),
      chroma: math.max(0.0, chroma ?? this.chroma),
      hue: ((hue ?? this.hue) % 360.0 + 360.0) % 360.0,
    );
  }

  String toCssString() =>
      'oklch(${lightness.toStringAsFixed(1)}% ${chroma.toStringAsFixed(3)} ${hue.toStringAsFixed(1)})';

  static bool _isLinearSrgbInGamut(double l, double a, double b) {
    final rgb = _oklabToLinearSrgb(l, a, b);
    const eps = 1e-9;
    return rgb[0] >= -eps &&
        rgb[0] <= 1.0 + eps &&
        rgb[1] >= -eps &&
        rgb[1] <= 1.0 + eps &&
        rgb[2] >= -eps &&
        rgb[2] <= 1.0 + eps;
  }

  static List<double> _oklabToLinearSrgb(double okl, double oka, double okb) {
    final l_ = okl + 0.3963377774 * oka + 0.2158037573 * okb;
    final m_ = okl - 0.1055613458 * oka - 0.0638541728 * okb;
    final s_ = okl - 0.0894841775 * oka - 1.2914855480 * okb;

    final l = l_ * l_ * l_;
    final m = m_ * m_ * m_;
    final s = s_ * s_ * s_;

    return [
      4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
      -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
      -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s,
    ];
  }

  static double _srgbToLinear(double c) {
    if (c <= 0.04045) return c / 12.92;
    return math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  }

  static double _linearToSrgb(double c) {
    if (c <= 0.0031308) return 12.92 * c;
    return 1.055 * math.pow(c, 1.0 / 2.4).toDouble() - 0.055;
  }

  static double _cbrt(double x) {
    if (x == 0) return 0;
    return x < 0
        ? -math.pow(-x, 1.0 / 3.0).toDouble()
        : math.pow(x, 1.0 / 3.0).toDouble();
  }

  @override
  List<Object?> get props => [lightness, chroma, hue, relativePercent];
}
