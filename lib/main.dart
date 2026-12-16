import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'blocs/studio_cubit.dart';
import 'screens/studio_home.dart';
import 'palette_link.dart';
import 'studio_palette_store.dart';
import 'widgets/studio_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Recipe? preview;
  final messenger = GlobalKey<ScaffoldMessengerState>();
  if (kIsWeb && Uri.base.hasQuery) {
    try {
      preview = importRecipe(Uri.base.toString());
    } on FormatException catch (e) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        messenger.currentState?.showSnackBar(
          SnackBar(
            content: Text(
              'Could not open palette. ${e.message}',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        );
      });
    }
  }
  final cubit = await StudioPaletteStore.local().open(preview: preview);
  runApp(
    StudioApp(messenger: messenger, cubit: cubit, showPalette: preview != null),
  );
}

/// Root Material 3 Perceptual Color Studio application showcasing
/// HSLuv alongside OKLCH and Material 3 HCT.
class const StudioApp({
  super.key,
  final StudioCubit? cubit,
  final GlobalKey<ScaffoldMessengerState>? messenger,
  final bool showPalette = false,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    const studioSeed = Color(0xFF6366F1);
    return BlocProvider<StudioCubit>(
      create: (_) => cubit ?? StudioCubit(),
      child: BlocBuilder<StudioCubit, StudioState>(
        buildWhen: (prev, next) => prev.themeMode != next.themeMode,
        builder: (context, state) {
          return MaterialApp(
            title: 'Chroma Folio',
            scaffoldMessengerKey: messenger,
            debugShowCheckedModeBanner: false,
            themeMode: state.themeMode,
            theme: buildStudioTheme(Brightness.light, studioSeed),
            darkTheme: buildStudioTheme(Brightness.dark, studioSeed),
            home: StudioHome(showPalette: showPalette),
          );
        },
      ),
    );
  }
}
