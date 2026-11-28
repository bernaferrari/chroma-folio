import 'dart:math' as math;

import 'package:bloc/bloc.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:equatable/equatable.dart';
import 'package:material_ui/material_ui.dart';

import '../models/accessibility_utils.dart';
import '../models/color_spaces.dart';

class const StudioState({
  required final List<StudioColor> palette,
  required final int selectedIndex,
  required final ColorSpaceMode activeSpace,
  required final ThemeMode themeMode,
  required final List<List<StudioColor>> undoStack,
  required final List<List<StudioColor>> redoStack,
  final int shuffleRevision = 0,
}) extends Equatable {
  factory initial({
    List<StudioColor>? palette,
    int selectedIndex = 0,
    ColorSpaceMode activeSpace = ColorSpaceMode.hsluv,
    ThemeMode themeMode = ThemeMode.light,
  }) {
    return StudioState(
      palette: palette ?? defaultStudioPalette(),
      selectedIndex: selectedIndex,
      activeSpace: activeSpace,
      themeMode: themeMode,
      undoStack: const [],
      redoStack: const [],
    );
  }

  StudioColor get activeColor => palette[selectedIndex];
  bool get canUndo => undoStack.isNotEmpty;
  bool get canRedo => redoStack.isNotEmpty;

  StudioState copyWith({
    List<StudioColor>? palette,
    int? selectedIndex,
    ColorSpaceMode? activeSpace,
    ThemeMode? themeMode,
    List<List<StudioColor>>? undoStack,
    List<List<StudioColor>>? redoStack,
    int? shuffleRevision,
  }) {
    return StudioState(
      palette: palette ?? this.palette,
      selectedIndex: selectedIndex ?? this.selectedIndex,
      activeSpace: activeSpace ?? this.activeSpace,
      themeMode: themeMode ?? this.themeMode,
      undoStack: undoStack ?? this.undoStack,
      redoStack: redoStack ?? this.redoStack,
      shuffleRevision: shuffleRevision ?? this.shuffleRevision,
    );
  }

  @override
  List<Object?> get props => [
    palette,
    selectedIndex,
    activeSpace,
    themeMode,
    undoStack,
    redoStack,
    shuffleRevision,
  ];
}

class StudioCubit({StudioState? initialState}) extends Cubit<StudioState> {
  this : super(initialState ?? StudioState.initial());

  List<StudioColor>? _scrubSnapshot;
  static const int _maxHistory = 30;

  void selectSlot(int index) {
    if (index < 0 || index >= state.palette.length) return;
    _scrubSnapshot = null;
    emit(state.copyWith(selectedIndex: index));
  }

  void setActiveColor(StudioColor color, {bool recordHistory = true}) {
    final updated = List<StudioColor>.from(state.palette);
    if (updated[state.selectedIndex] == color) return;
    final undo = recordHistory
        ? _pushUndo(state.undoStack, state.palette)
        : state.undoStack;
    updated[state.selectedIndex] = color;
    emit(
      state.copyWith(
        palette: updated,
        undoStack: undo,
        redoStack: recordHistory ? const [] : state.redoStack,
      ),
    );
  }

  void beginScrub() {
    _scrubSnapshot = List<StudioColor>.from(state.palette);
  }

  void scrubChannel(int channelIndex, double newValue) {
    final updatedColor = state.activeColor.withChannelValue(
      state.activeSpace,
      channelIndex,
      newValue,
    );
    setActiveColor(updatedColor, recordHistory: false);
  }

  void endScrub() {
    final snap = _scrubSnapshot;
    _scrubSnapshot = null;
    if (snap != null && !listEquals(snap, state.palette)) {
      emit(
        state.copyWith(
          undoStack: _pushUndo(state.undoStack, snap),
          redoStack: const [],
        ),
      );
    }
  }

  void setSpaceMode(ColorSpaceMode mode) {
    emit(state.copyWith(activeSpace: mode));
  }

  void toggleThemeMode() {
    final next = state.themeMode == ThemeMode.dark
        ? ThemeMode.light
        : ThemeMode.dark;
    emit(state.copyWith(themeMode: next));
  }

  void shufflePalette() {
    _scrubSnapshot = null;
    final seedHue = math.Random().nextDouble() * 360.0;
    emit(
      state.copyWith(
        palette: generateHarmoniousPalette(
          seedHue,
          count: state.palette.length,
        ),
        shuffleRevision: state.shuffleRevision + 1,
        undoStack: _pushUndo(state.undoStack, state.palette),
        redoStack: const [],
      ),
    );
  }

  /// Duplicates the active swatch onto the end of the palette.
  void addSlot() {
    _scrubSnapshot = null;
    if (state.palette.length >= maxStudioPaletteLength) return;
    final updated = [...state.palette, state.activeColor];
    emit(
      state.copyWith(
        palette: updated,
        selectedIndex: updated.length - 1,
        undoStack: _pushUndo(state.undoStack, state.palette),
        redoStack: const [],
      ),
    );
  }

  /// Removes the selected swatch, keeping at least two in the palette.
  void removeSlot() {
    _scrubSnapshot = null;
    if (state.palette.length <= 2) return;
    final updated = List<StudioColor>.from(state.palette)
      ..removeAt(state.selectedIndex);
    emit(
      state.copyWith(
        palette: updated,
        selectedIndex: math.min(state.selectedIndex, updated.length - 1),
        undoStack: _pushUndo(state.undoStack, state.palette),
        redoStack: const [],
      ),
    );
  }

  /// Replaces the palette, which may change how many swatches it has.
  void applyColorsToPalette(List<StudioColor> colors, {int? selectedIndex}) {
    if (colors.isEmpty) return;
    _scrubSnapshot = null;
    emit(
      state.copyWith(
        palette: List.of(colors),
        selectedIndex: _clampSlot(selectedIndex ?? state.selectedIndex, colors),
        undoStack: _pushUndo(state.undoStack, state.palette),
        redoStack: const [],
      ),
    );
  }

  bool fixActiveColorContrast(double targetRatio, Color against) {
    final solved = solveHsluvForContrast(
      state.activeColor.hsluv,
      against,
      targetRatio,
    );
    if (solved == null) return false;
    setActiveColor(
      state.activeColor.withChannelValue(
        ColorSpaceMode.hsluv,
        2,
        solved.lightness,
      ),
    );
    return true;
  }

  void undo() {
    _scrubSnapshot = null;
    if (state.undoStack.isEmpty) return;
    final prev = state.undoStack.last;
    final nextUndo = state.undoStack.sublist(0, state.undoStack.length - 1);
    final nextRedo = [...state.redoStack, state.palette];
    emit(
      state.copyWith(
        palette: prev,
        selectedIndex: _clampSlot(state.selectedIndex, prev),
        undoStack: nextUndo,
        redoStack: nextRedo,
      ),
    );
  }

  void redo() {
    _scrubSnapshot = null;
    if (state.redoStack.isEmpty) return;
    final next = state.redoStack.last;
    final nextRedo = state.redoStack.sublist(0, state.redoStack.length - 1);
    final nextUndo = [...state.undoStack, state.palette];
    emit(
      state.copyWith(
        palette: next,
        selectedIndex: _clampSlot(state.selectedIndex, next),
        undoStack: nextUndo,
        redoStack: nextRedo,
      ),
    );
  }

  static int _clampSlot(int index, List<StudioColor> palette) =>
      index.clamp(0, palette.length - 1);

  List<List<StudioColor>> _pushUndo(
    List<List<StudioColor>> stack,
    List<StudioColor> snapshot,
  ) {
    final next = [...stack, snapshot];
    if (next.length > _maxHistory) {
      return next.sublist(next.length - _maxHistory);
    }
    return next;
  }
}
