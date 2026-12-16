import 'package:chroma_folio_core/harmony.dart';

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
  HarmonyChordSpec harmony(
    String title,
    List<double> offsets,
    PosterStyle style, {
    bool darkGround = false,
  }) {
    final swatches = harmonyColors(
      active,
      baseHue,
      channels[1].value,
      channels[2].value,
      offsets,
      (h, s, l) => StudioColor.fromSpace(
        space,
        hue: h,
        saturationPct: s,
        lightnessPct: l,
      ),
    );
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
    harmony('Analogous', offsetsByStyle['analogous']!, PosterStyle.arches),
    harmony(
      'Complementary',
      offsetsByStyle['complementary']!,
      PosterStyle.sun,
      darkGround: true,
    ),
    harmony('Triadic', offsetsByStyle['triadic']!, PosterStyle.grid),
    harmony(
      'Split complementary',
      offsetsByStyle['splitComplementary']!,
      PosterStyle.overprint,
      darkGround: true,
    ),
  ];
}
