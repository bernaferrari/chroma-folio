import 'dart:convert';
import 'dart:math' as math;

import 'engine.dart';

typedef Json = Map<String, Object?>;
const hexPattern = r'^#?[a-fA-F0-9]{6}$';
const hexSchema = {
  'type': 'string',
  'pattern': hexPattern,
  'description': 'Six hex digits with optional #',
};

int parseHexColor(Object? value) {
  if (value is! String || !RegExp(hexPattern).hasMatch(value)) {
    throw const FormatException('Use six hex digits per color');
  }
  return int.parse(value.replaceFirst('#', ''), radix: 16) | 0xff000000;
}

String hexColor(int color) =>
    '#${(color & 0xffffff).toRadixString(16).toUpperCase().padLeft(6, '0')}';
double luminance(int color) {
  double channel(int shift) {
    final c = ((color >> shift) & 255) / 255;
    return c <= .04045
        ? c / 12.92
        : math.pow((c + .055) / 1.055, 2.4).toDouble();
  }

  return .2126 * channel(16) + .7152 * channel(8) + .0722 * channel(0);
}

double ratio(int a, int b) {
  final x = luminance(a) + .05, y = luminance(b) + .05;
  return math.max(x, y) / math.min(x, y);
}

class const Recipe(
  final List<int> colors, {
  final String space = defaultSpace,
  final int selected = 0,
}) {
  Json toJson() => {
    'colors': colors.map(hexColor).toList(),
    'space': space,
    'selected': selected,
  };
  Uri get url => Uri.https('bernaferrari.github.io', '/$slug/', {
    'colors': colors.map((c) => hexColor(c).substring(1)).join(','),
    'space': space,
    'selected': '$selected',
  });
}

Recipe resolve(Json input) {
  for (final key in input.keys) {
    if (!fields.containsKey(key) || input[key] == null) {
      throw FormatException('Unexpected field or missing value for $key');
    }
  }
  final hasColors = input.containsKey('colors');
  if (hasColors == input.containsKey('seed')) {
    throw const FormatException('Provide either colors or a seed');
  }
  final space = input['space'] ?? defaultSpace;
  if (space is! String || !spaces.contains(space)) {
    throw FormatException('Expected one of $spaces');
  }
  final List<int> colors;
  if (hasColors) {
    for (final field in generation.keys) {
      if (input.containsKey(field)) {
        throw FormatException('Use $field with a seed instead of colors');
      }
    }
    final raw = input['colors'];
    if (raw is! List || raw.length < minColors || raw.length > maxColors) {
      throw FormatException('Expected $sizeLabel colors');
    }
    colors = raw.map(parseHexColor).toList();
  } else {
    colors = generate(parseHexColor(input['seed']), input, space);
  }
  final selected = input['selected'] ?? 0;
  if (selected is! int || selected < 0 || selected >= colors.length) {
    throw const FormatException('selected must be a zero-based palette index');
  }
  return Recipe(colors, space: space, selected: selected);
}

Recipe importRecipe(String source) {
  final text = source.trim();
  if (text.startsWith('https://') || text.startsWith('http://')) {
    final data = <String, Object?>{};
    for (final e in Uri.parse(text).queryParametersAll.entries) {
      if (e.value.length != 1) {
        throw FormatException('Duplicate parameter ${e.key}');
      }
      data[e.key] = decodeField(e.key, e.value.single);
    }
    return resolve(data);
  }
  final decoded = jsonDecode(text);
  if (decoded is List) return resolve({'colors': decoded});
  if (decoded is Json) {
    final raw = decoded.containsKey('recipe') ? decoded['recipe'] : decoded;
    if (raw is Json) return resolve(raw);
  }
  throw const FormatException('Paste a preview URL or palette JSON');
}

Object decodeField(String key, String text) => switch (key) {
  'colors' => text.split(',').map((s) => s.trim()).toList(),
  'selected' || 'count' => int.parse(text),
  _ => text,
};
const fields = <String, Object?>{
  'seed': hexSchema,
  'colors': {
    'type': 'array',
    'items': hexSchema,
    'description': 'Ordered sRGB swatches',
    'minItems': minColors,
    'maxItems': maxColors,
  },

  'space': {'type': 'string', 'enum': spaces},
  'selected': {'type': 'integer', 'minimum': 0, 'maximum': maxColors - 1},
  ...generation,
};

Json contrastReport(Recipe recipe) {
  final colors = recipe.colors;
  final pairs = <Json>[];
  for (var i = 0; i < colors.length; i++) {
    for (var j = i + 1; j < colors.length; j++) {
      final value = ratio(colors[i], colors[j]);
      pairs.add({
        'indices': [i, j],
        'colors': [hexColor(colors[i]), hexColor(colors[j])],
        'ratio': value,
        'normalTextAA': value >= 4.5,
        'largeTextAA': value >= 3,
        'normalTextAAA': value >= 7,
      });
    }
  }
  return {
    'pairs': pairs,
    'foregrounds': [
      for (final c in colors)
        {
          'background': hexColor(c),
          'ink': luminance(c) > .179 ? '#000000' : '#FFFFFF',
          'ratio': ratio(c, luminance(c) > .179 ? 0 : 0xffffff),
        },
    ],
  };
}

enum Operation(final String tool, final String description) {
  generate(
    'generate_palette',
    'Generate from seed or inspect an ordered palette of $sizeLabel colors.',
  ),
  compare(
    'compare_palettes',
    'Compare $comparison using a seed or the selected palette color.',
  ),
  audit(
    'audit_contrast',
    'Check every swatch pair at 3, 4.5 and 7 to 1 and suggest text colors.',
  ),
  export('export_palette', 'Export a palette as source code or hex.'),
  preview('create_preview_url', 'Make an editable palette link locally.');

  Json get schema => {
    'type': 'object',
    'properties': {
      ...fields,
      if (this == export) 'format': {'type': 'string', 'enum': formats},
    },
    'oneOf': [
      {
        'required': ['seed'],
      },
      {
        'required': ['colors'],
      },
    ],
    'additionalProperties': false,
  };

  Json run(Json args) {
    final data = Json.of(args);
    final format = this == export && data.containsKey('format')
        ? data.remove('format')
        : 'hex';
    if (format is! String || !formats.contains(format)) {
      throw FormatException('Choose a format from $formats');
    }
    final recipe = resolve(data);
    return switch (this) {
      generate => {...describe(recipe), ...details(recipe)},
      preview => describe(recipe),
      audit => {...describe(recipe), ...contrastReport(recipe)},
      export => {
        ...describe(recipe),
        'format': format,
        'content': exportPalette(recipe, format),
      },
      compare => {'palettes': comparePalettes(recipe, data)},
    };
  }
}

Json describe(Recipe recipe) => {
  'recipe': recipe.toJson(),
  'url': recipe.url.toString(),
};
Json manifest() => {
  'version': 1,
  'commands': {
    for (final op in Operation.values)
      op.name: {
        'tool': op.tool,
        'description': op.description,
        'inputSchema': op.schema,
      },
  },
};
