import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'studio_color.dart';

enum PosterStyle {
  /// The lead color sets behind horizon bands of the others.
  sun,

  /// Nested arches, the lead color outermost.
  arches,

  /// A Bauhaus grid: the lead as a big quarter disc, the rest as tiles.
  grid,

  /// Overlapping discs that mix like riso ink (or glow, on a dark ground).
  overprint,
}

/// Everything a harmony preview needs, independent of its screen widgets.
class const HarmonyChordSpec({
  required final String title,
  required final List<double> hues,
  required final PosterStyle style,
  required final bool darkGround,
  required final List<StudioColor> colors,
  required final List<Color> dots,
}) {
  /// The poster leads with the partners, so the picked color (already on
  /// screen everywhere else) is not the biggest shape.
  List<Color> get posterColors {
    final swatches = [for (final swatch in colors) swatch.color];
    if (swatches.length < 3) return swatches;
    return [swatches[1], swatches[2], swatches[0], ...swatches.skip(3)];
  }

  /// Picks the lightest or darkest partner as the poster's ground.
  int posterBackground(List<Color> swatches) {
    var best = swatches.length - 1;
    for (var i = 1; i < swatches.length; i++) {
      final luminance = swatches[i].computeLuminance();
      final current = swatches[best].computeLuminance();
      if (darkGround ? luminance < current : luminance > current) best = i;
    }
    return best;
  }
}

/// Builds the four harmony proposals for [active] in [space].
List<HarmonyChordSpec> buildHarmonyChords(
  StudioColor active,
  ColorSpaceMode space,
  int count,
) {
  final channels = active.channelsFor(space);
  final baseHue = channels[0].value;
  final saturation = math.max(channels[1].value, 55.0);
  final partnerTone = channels[2].value.clamp(45.0, 68.0);

  StudioColor tint(double hue, double tone, double intensity) =>
      StudioColor.fromSpace(
        space,
        hue: hue,
        saturationPct: math.min(saturation * intensity, 100.0),
        lightnessPct: tone,
      );

  HarmonyChordSpec harmony(
    String title,
    List<double> offsets,
    PosterStyle style, {
    bool darkGround = false,
  }) {
    final first = baseHue + offsets.first;
    final second = baseHue + offsets.last;
    final twoHues = offsets.length == 1;
    final swatches = [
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
    return HarmonyChordSpec(
      title: title,
      hues: [baseHue, for (final offset in offsets) baseHue + offset],
      style: style,
      darkGround: darkGround,
      colors: swatches.take(count).toList(),
      dots: [
        for (final swatch in swatches.take(offsets.length + 1)) swatch.color,
      ],
    );
  }

  return [
    harmony('Analogous', [-30, 30], PosterStyle.arches),
    harmony('Complementary', [180], PosterStyle.sun, darkGround: true),
    harmony('Triadic', [120, 240], PosterStyle.grid),
    harmony(
      'Split complementary',
      [150, 210],
      PosterStyle.overprint,
      darkGround: true,
    ),
  ];
}
