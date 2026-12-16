import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:chroma_folio_core/tools.dart';
import 'package:chroma_folio_core/engine.dart';
import 'package:chroma_folio/models/color_spaces.dart';
import 'package:chroma_folio/studio_palette_store.dart';
import 'package:chroma_folio/palette_link.dart';

void main() {
  test(
    'all harmonies and scale steps match the Flutter studio in all spaces',
    () {
      for (final seed in [0xff4671ab, 0xffe8a317, 0xff000000, 0xffffffff]) {
        final active = StudioColor.fromColor(Color(seed));
        for (final space in ColorSpaceMode.values) {
          final chords = buildHarmonyChords(active, space, 8);
          final compared =
              Operation.compare.run({
                    'seed': hexColor(seed),
                    'space': space.name,
                    'count': 8,
                  })['palettes']
                  as List<Json>;
          for (final (index, chord) in chords.indexed) {
            final recipe = importRecipe(jsonEncode(compared[index]));
            expect(
              recipe.colors.map(hexColor),
              chord.colors.map((c) => c.hex),
              reason: '$space $seed $index',
            );
            expect(
              exportPalette(recipe, 'tailwind'),
              tailwindScale(active.tonalRamp(space)),
              reason: '$space $seed',
            );
          }
        }
      }
    },
  );
  test(
    'link opens without replacing a saved palette and can be undone',
    () async {
      String? snapshot;
      final store = StudioPaletteStore(
        read: () async => snapshot,
        write: (value) async {
          snapshot = value;
        },
      );
      final saved = await store.open();
      final old = snapshot;
      final recipe = resolve({'seed': '004488', 'space': 'hct', 'selected': 2});
      final cubit = await store.open(preview: recipe);
      await Future<void>.delayed(Duration.zero);
      expect(snapshot, old);
      expect(currentRecipe(cubit.state).toJson(), recipe.toJson());
      cubit.undo();
      expect(cubit.state.palette, saved.state.palette);
      await cubit.close();
      await saved.close();
    },
  );
  test('palette links, generated JSON and exports round-trip in order', () {
    final result = Operation.generate.run({'seed': 'E8A317'});
    final recipe = importRecipe(jsonEncode(result));
    expect(importRecipe(result['url'] as String).toJson(), recipe.toJson());
    for (final format in formats) {
      expect(
        Operation.export.run({...recipe.toJson(), 'format': format})['content'],
        isNotEmpty,
      );
    }
  });
  test('pair checks use actual swatches and reject malformed inputs', () {
    final data = {
      'colors': ['FFFFFF', '000000', 'FFFFFF', 'fefefe'],
    };
    final pairs = Operation.audit.run(data)['pairs'] as List<Json>;
    expect(pairs, hasLength(6));
    expect(pairs.first['ratio'], closeTo(21, 1e-9));
    expect(pairs[1]['normalTextAA'], false);
    for (final input in <Json>[
      {},
      {
        'colors': ['xyz'],
      },
      {'seed': '000000', 'invalid': 1},
      {...data, 'seed': '000000'},
    ]) {
      expect(() => resolve(input), throwsFormatException);
    }
  });
}
