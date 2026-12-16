import 'dart:math' as math;

const offsetsByStyle = <String, List<double>>{
  'analogous': [-30, 30],
  'complementary': [180],
  'triadic': [120, 240],
  'splitComplementary': [150, 210],
};
const tokens = [50, 100, 200, 300, 400, 500, 600, 700, 800, 900, 950];
const stops = <double>[96, 90, 82, 72, 62, 52, 43, 34, 25, 17, 10];

List<T> harmonyColors<T>(
  T active,
  double baseHue,
  double strength,
  double level,
  List<double> offsets,
  T Function(double h, double s, double l) sample,
) {
  final saturation = math.max(strength, 55.0);
  final partnerTone = level.clamp(45.0, 68.0);

  T tint(double hue, double tone, double intensity) =>
      sample(hue, math.min(saturation * intensity, 100.0), tone);
  final first = baseHue + offsets.first;
  final second = baseHue + offsets.last;
  final twoHues = offsets.length == 1;
  return [
    active,
    tint(first, partnerTone, 1),
    tint(
      second,
      twoHues ? partnerTone + 22 : partnerTone + 6,
      twoHues ? 0.75 : 0.9,
    ),
    tint(first, 93, 0.3),
    tint(second, 24, 0.7),
    tint(baseHue, 80, 0.55),
    tint(baseHue, 30, 0.8),
    tint(second, 86, 0.4),
  ];
}
