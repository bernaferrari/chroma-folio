import 'blocs/studio_cubit.dart';
import 'models/studio_color.dart';

import 'package:chroma_folio_core/tools.dart';
import 'package:material_ui/material_ui.dart';
export 'package:chroma_folio_core/tools.dart' show Recipe, importRecipe;

Future<Recipe?> askForPalette(BuildContext context) {
  var source = '';
  String? error;
  return showDialog<Recipe>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) => AlertDialog(
        scrollable: true,
        title: const Text('Import palette'),
        content: SizedBox(
          width: 430,
          child: TextField(
            autofocus: true,
            minLines: 3,
            maxLines: 6,
            decoration: InputDecoration(
              hintText: 'Paste a palette link or JSON',
              errorText: error,
              errorMaxLines: 3,
            ),
            onChanged: (text) {
              source = text;
              if (error != null) update(() => error = null);
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              try {
                final recipe = importRecipe(source);
                Navigator.pop(ctx, recipe);
              } on FormatException catch (e) {
                update(() => error = e.message);
              }
            },
            child: const Text('Open palette'),
          ),
        ],
      ),
    ),
  );
}

void applyRecipe(StudioCubit cubit, Recipe recipe) {
  cubit.setSpaceMode(ColorSpaceMode.values.byName(recipe.space));
  cubit.applyColorsToPalette([
    for (final color in recipe.colors) StudioColor.fromColor(Color(color)),
  ], selectedIndex: recipe.selected);
}

Recipe currentRecipe(StudioState state) => Recipe(
  [for (final swatch in state.palette) swatch.color.toARGB32()],
  selected: state.selectedIndex,
  space: state.activeSpace.name,
);
