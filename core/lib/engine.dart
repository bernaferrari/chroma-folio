import 'cylindrical.dart';

import 'package:material_color_utilities/material_color_utilities.dart';

import 'src/hsluv/hsluv.dart';
import 'tools.dart';
import 'harmony.dart';
import 'oklch.dart';

const slug = 'chroma-folio';
const minColors = 2, maxColors = 8, sizeLabel = '2 to 8';
const comparison = 'four harmonies';

const defaultSpace = 'hsluv';
const spaces = ['hsluv', 'oklch', 'hct', 'hsl', 'hsv'];
const formats = ['hex', 'css', 'p3', 'flutter', 'tailwind'];
const generation = {
  'harmony': {
    'type': 'string',
    'enum': ['analogous', 'complementary', 'triadic', 'splitComplementary'],
  },
  'count': {'type': 'integer', 'minimum': 2, 'maximum': 8},
};

typedef Triple = (double, double, double);
Triple rgb(int color) => (
  ((color >> 16) & 255) / 255,
  ((color >> 8) & 255) / 255,
  (color & 255) / 255,
);
int pack(Triple values) {
  int byte(double c) => (c.clamp(0, 1) * 255).round();
  final (r, g, b) = values;
  return 0xff000000 | (byte(r) << 16) | (byte(g) << 8) | byte(b);
}

OklchColor oklch(int color) {
  final (r, g, b) = rgb(color);
  return OklchColor.fromRgb(r, g, b);
}

Triple coordinates(int seed, String space) {
  final (r, g, b) = rgb(seed);
  switch (space) {
    case 'hsluv':
      final c = Hsluv.rgbToHsluv([r, g, b]);
      return (c[0].clamp(0, 360), c[1].clamp(0, 100), c[2].clamp(0, 100));
    case 'oklch':
      final c = oklch(seed);
      return (c.hue, c.relativeSaturationPercent, c.lightness);
    case 'hct':
      final c = Hct.fromInt(seed);
      final max = Hct.from(c.hue, 150, c.tone).chroma;
      return (
        c.hue,
        max <= .001 ? 0.0 : (c.chroma / max * 100).clamp(0, 100),
        c.tone,
      );
    default:
      final (h, s, l) = space == 'hsl'
          ? hslFromRgb(r, g, b)
          : hsvFromRgb(r, g, b);
      return (h, s * 100, l * 100);
  }
}

int sample(String space, double hue, double strength, double level) {
  final h = ((hue % 360.0) + 360.0) % 360.0;
  switch (space) {
    case 'hsluv':
      final c = Hsluv.hsluvToRgb([h, strength, level]);
      return pack((c[0], c[1], c[2]));
    case 'oklch':
      return pack(
        OklchColor.fromRelative(
          hue: h,
          saturationPercent: strength,
          lightness: level,
        ).toRgb(),
      );
    case 'hct':
      return Hct.from(
        h,
        Hct.from(h, 150, level).chroma * (strength / 100),
        level,
      ).toInt();
    default:
      return pack(
        space == 'hsl'
            ? hslToRgb(h, strength / 100, level / 100)
            : hsvToRgb(h, strength / 100, level / 100),
      );
  }
}

List<int> generate(int seed, Json data, String space) {
  final count = data['count'] ?? 6;
  final offsets = offsetsByStyle[data['harmony'] ?? 'analogous'];
  if (count is! int || count < 2 || count > 8 || offsets == null) {
    throw const FormatException('Expected a known harmony and 2 to 8 colors');
  }
  final (h, s, l) = coordinates(seed, space);
  return harmonyColors(
    seed,
    h,
    s,
    l,
    offsets,
    (a, b, c) => sample(space, a, b, c),
  ).take(count).toList();
}

Map<String, String> ramp(Recipe recipe) {
  final (h, s, _) = coordinates(recipe.colors[recipe.selected], recipe.space);
  return {
    for (final (i, token) in tokens.indexed)
      '$token': hexColor(sample(recipe.space, h, s, stops[i])),
  };
}

Json details(Recipe recipe) => {
  'scale': ramp(recipe),
  'oklch': [for (final color in recipe.colors) oklch(color).toCssString()],
};
List<Json> comparePalettes(Recipe recipe, Json data) => [
  for (final style in offsetsByStyle.keys)
    {
      'harmony': style,
      ...describe(
        Recipe(
          generate(recipe.colors[recipe.selected], {
            'count': recipe.colors.length,
            'harmony': style,
          }, recipe.space),
          space: recipe.space,
        ),
      ),
    },
];

String p3(int color) {
  final (r, g, b) = rgb(color);
  final x = Hsluv.toLinear(r), y = Hsluv.toLinear(g), z = Hsluv.toLinear(b);
  final components = [
    .82246197 * x + .17753803 * y,
    .0331942 * x + .9668058 * y,
    .01708263 * x + .07239744 * y + .91051993 * z,
  ];
  return 'color(display-p3 ${components.map((c) => Hsluv.fromLinear(c).toStringAsFixed(6)).join(' ')})';
}

String exportPalette(Recipe recipe, String format) {
  final colors = recipe.colors;
  switch (format) {
    case 'hex':
      return colors.map(hexColor).join(', ');
    case 'css' || 'p3':
      return ':root {\n${[for (final (i, c) in colors.indexed) '  --color-${i + 1}: ${format == 'p3' ? p3(c) : oklch(c).toCssString()};'].join('\n')}\n}';
    case 'flutter':
      return 'const palette = <Color>[\n${colors.map((c) => '  Color(0xFF${hexColor(c).substring(1)}),').join('\n')}\n];';
    case 'tailwind':
      return 'primary: {\n${ramp(recipe).entries.map((e) => "  '${e.key}': '${e.value}',").join('\n')}\n}';
    default:
      throw FormatException('Unknown format $format');
  }
}
