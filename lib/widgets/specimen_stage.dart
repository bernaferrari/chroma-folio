import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../blocs/studio_cubit.dart';
import '../models/accessibility_utils.dart';
import '../models/color_spaces.dart';
import 'studio_theme.dart';

/// The picked color shown as itself, with its name, its codes and the
/// palette it belongs to.
class const SpecimenStage({
  super.key,

  /// Whether the stage fills a tall side panel or sits as a compact card.
  required final bool expanded,
}) extends StatefulWidget {
  @override
  State<SpecimenStage> createState() => _SpecimenStageState();
}

class _SpecimenStageState extends State<SpecimenStage> {
  int? _shuffleRevision;
  Color? _contrastReference;

  @override
  void initState() {
    super.initState();
    ColorNameLookup.ensureLoaded().then((_) {
      if (mounted) setState(() {});
    });
  }

  String _coordinates(StudioColor color, ColorSpaceMode space) {
    switch (space) {
      case ColorSpaceMode.oklch:
        return '${color.oklch.lightness.round()}%  '
            '${color.oklch.chroma.toStringAsFixed(2)}  '
            '${color.oklch.hue.round()}°';
      case ColorSpaceMode.hct:
        return '${color.hctHue.round()}°  '
            '${color.hctChroma.round()}  '
            '${color.hctTone.round()}';
      case ColorSpaceMode.hsl:
        return '${color.hsl.hue.round()}°  '
            '${(color.hsl.saturation * 100).round()}%  '
            '${(color.hsl.lightness * 100).round()}%';
      case ColorSpaceMode.hsv:
        return '${color.hsv.hue.round()}°  '
            '${(color.hsv.saturation * 100).round()}%  '
            '${(color.hsv.value * 100).round()}%';
      case ColorSpaceMode.hsluv:
        return '${color.hsluv.hue.round()}°  '
            '${color.hsluv.saturation.round()}%  '
            '${color.hsluv.lightness.round()}%';
    }
  }

  Future<void> _enterColor(StudioColor current) async {
    final cubit = context.read<StudioCubit>();
    final result = await showDialog<Color>(
      context: context,
      builder: (_) => _ColorEntryDialog(current: current),
    );
    if (result != null) cubit.setActiveColor(StudioColor.fromColor(result));
  }

  @override
  Widget build(BuildContext context) {
    final expanded = widget.expanded;
    return BlocBuilder<StudioCubit, StudioState>(
      buildWhen: (prev, next) =>
          prev.palette != next.palette ||
          prev.selectedIndex != next.selectedIndex ||
          prev.activeSpace != next.activeSpace ||
          prev.shuffleRevision != next.shuffleRevision,
      builder: (context, state) {
        final cubit = context.read<StudioCubit>();
        final active = state.activeColor;
        final name = ColorNameLookup.nearestNameSync(active.color) ?? '';
        final shuffled =
            _shuffleRevision != null &&
            _shuffleRevision != state.shuffleRevision;
        _shuffleRevision = state.shuffleRevision;
        final reduceMotion = MediaQuery.disableAnimationsOf(context);

        return TweenAnimationBuilder<Color?>(
          key: ValueKey(reduceMotion),
          tween: ColorTween(end: active.color),
          duration: shuffled && !reduceMotion
              ? const Duration(milliseconds: 220)
              : Duration.zero,
          curve: Curves.easeOutCubic,
          child: _PaletteTray(
            palette: state.palette,
            selectedIndex: state.selectedIndex,
            onSelect: (index) {
              if (index == state.selectedIndex) return;
              HapticFeedback.selectionClick();
              cubit.selectSlot(index);
            },
            onAdd: state.palette.length < maxStudioPaletteLength
                ? cubit.addSlot
                : null,
            onRemove: state.palette.length > 2 ? cubit.removeSlot : null,
            onShuffle: () {
              HapticFeedback.lightImpact();
              cubit.shufflePalette();
            },
          ),
          builder: (context, color, palette) {
            final displayed = color ?? active.color;
            final ink = contrastingTextColor(displayed);
            return Container(
              key: const ValueKey('specimen_background'),
              decoration: BoxDecoration(
                color: displayed,
                borderRadius: BorderRadius.circular(expanded ? 32 : 28),
                border: Border.all(color: ink.withValues(alpha: 0.08)),
                boxShadow: [
                  BoxShadow(
                    color: displayed.withValues(alpha: 0.26),
                    blurRadius: 32,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              padding: EdgeInsets.all(expanded ? 24 : 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: expanded ? MainAxisSize.max : MainAxisSize.min,
                children: [
                  if (expanded) const Spacer(),
                  Text(
                    name,
                    maxLines: expanded ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: studioDisplayStyle(
                      context,
                      fontSize: expanded ? 56 : 38,
                      height: 1.0,
                      letterSpacing: -0.6,
                      color: ink,
                    ),
                  ),
                  SizedBox(height: expanded ? 14 : 10),
                  LayoutBuilder(
                    builder: (context, metaConstraints) {
                      final reference =
                          _contrastReference ??
                          contrastingTextColor(active.color);
                      final hexControls = Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _HexLabel(
                            hex: active.hex,
                            ink: ink,
                            onTap: () => copyWithFeedback(context, active.hex),
                          ),
                          const SizedBox(width: 2),
                          _QuietIconButton(
                            icon: Icons.edit_outlined,
                            tooltip: 'Enter a color',
                            ink: ink,
                            onTap: () => _enterColor(active),
                          ),
                          const SizedBox(width: 2),
                          _ContrastBadge(
                            ratio: wcagContrastRatio(active.color, reference),
                            ink: ink,
                            reference: reference,
                            isAutomaticReference: _contrastReference == null,
                            palette: state.palette,
                            onReferenceChanged: (reference) =>
                                setState(() => _contrastReference = reference),
                            onFix: () {
                              final fixed = cubit.fixActiveColorContrast(
                                4.5,
                                reference,
                              );
                              if (fixed) HapticFeedback.selectionClick();
                            },
                          ),
                        ],
                      );
                      final coordinates = Text(
                        _coordinates(active, state.activeSpace),
                        maxLines: 1,
                        overflow: TextOverflow.fade,
                        softWrap: false,
                        textAlign: TextAlign.end,
                        style: studioMonoStyle(
                          context,
                          fontSize: 12,
                          color: ink.withValues(alpha: 0.7),
                        ),
                      );
                      if (metaConstraints.maxWidth < 340) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            hexControls,
                            const SizedBox(height: 5),
                            Align(
                              alignment: Alignment.centerRight,
                              child: coordinates,
                            ),
                          ],
                        );
                      }
                      return Row(
                        children: [
                          hexControls,
                          const SizedBox(width: 12),
                          Expanded(child: coordinates),
                        ],
                      );
                    },
                  ),
                  SizedBox(height: expanded ? 16 : 12),
                  palette!,
                ],
              ),
            );
          },
        );
      },
    );
  }
}

/// A menu for checking contrast against automatic, fixed, or palette
/// reference colors. Below AA it also offers a one-tap repair.
class const _ContrastBadge({
  required final double ratio,
  required final Color ink,
  required final Color reference,
  required final bool isAutomaticReference,
  required final List<StudioColor> palette,
  required final ValueChanged<Color?> onReferenceChanged,
  required final VoidCallback onFix,
}) extends StatelessWidget {
  String _referenceName(Color color) {
    if (color == Colors.white) return 'white';
    if (color == Colors.black) return 'black';
    final index = palette.indexWhere((swatch) => swatch.color == color);
    return index >= 0 ? 'swatch ${index + 1}' : colorToHex(color);
  }

  Widget _referenceDot(Color? color, Color ink) {
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: ink.withValues(alpha: 0.24)),
      ),
      child: color == null
          ? Icon(Icons.auto_awesome, size: 10, color: ink)
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final needsFix = ratio < 4.5;
    final label = '${ratio.toStringAsFixed(1)}:1';
    final referenceName = isAutomaticReference
        ? 'automatic ink'
        : _referenceName(reference);
    return MenuAnchor(
      menuChildren: [
        if (needsFix)
          MenuItemButton(
            onPressed: onFix,
            leadingIcon: const Icon(Icons.auto_fix_high, size: 16),
            child: const Text('Fix to AA'),
          ),
        MenuItemButton(
          onPressed: () => onReferenceChanged(null),
          leadingIcon: _referenceDot(null, ink),
          child: const Text('Automatic ink'),
        ),
        MenuItemButton(
          onPressed: () => onReferenceChanged(Colors.white),
          leadingIcon: _referenceDot(Colors.white, ink),
          child: const Text('White'),
        ),
        MenuItemButton(
          onPressed: () => onReferenceChanged(Colors.black),
          leadingIcon: _referenceDot(Colors.black, ink),
          child: const Text('Black'),
        ),
        for (var i = 0; i < palette.length; i++)
          MenuItemButton(
            onPressed: () => onReferenceChanged(palette[i].color),
            leadingIcon: _referenceDot(palette[i].color, ink),
            child: Text('Swatch ${i + 1}'),
          ),
      ],
      builder: (context, controller, child) {
        return Tooltip(
          message: 'Contrast against $referenceName',
          waitDuration: const Duration(milliseconds: 400),
          child: Semantics(
            button: true,
            label: 'Contrast ratio $label against $referenceName',
            child: InkResponse(
              radius: 24,
              customBorder: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              onTap: () =>
                  controller.isOpen ? controller.close() : controller.open(),
              child: SizedBox(
                height: 44,
                child: Center(
                  child: Container(
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: ink.withValues(alpha: needsFix ? 0.13 : 0.07),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    alignment: Alignment.center,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          label,
                          maxLines: 1,
                          style: studioMonoStyle(
                            context,
                            fontSize: 11,
                            fontWeight: needsFix
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: ink.withValues(alpha: needsFix ? 0.9 : 0.62),
                          ),
                        ),
                        const SizedBox(width: 3),
                        Icon(
                          Icons.arrow_drop_down,
                          size: 13,
                          color: ink.withValues(alpha: 0.55),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The hex value set as plain type on the color; tap to copy it.
class const _HexLabel({
  required final String hex,
  required final Color ink,
  required final VoidCallback onTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Copy',
      waitDuration: const Duration(milliseconds: 400),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: InkResponse(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: SizedBox(
            height: 44,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  hex,
                  style: studioMonoStyle(
                    context,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: ink,
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.copy_rounded,
                  size: 15,
                  color: ink.withValues(alpha: 0.6),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// An icon with no plate behind it, for sitting directly on a color.
class const _QuietIconButton({
  required final IconData icon,
  required final String tooltip,
  required final Color ink,
  required final VoidCallback onTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 400),
      child: Semantics(
        button: true,
        label: tooltip,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: InkResponse(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox.square(
              dimension: 44,
              child: Center(
                child: Icon(icon, size: 16, color: ink.withValues(alpha: 0.6)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The palette as a strip of paint in a paper tray, with shuffle at its end.
///
/// The colors touch each other, except the selected one, which stands apart
/// from its neighbours as its own chip.
class const _PaletteTray({
  required final List<StudioColor> palette,
  required final int selectedIndex,
  required final ValueChanged<int> onSelect,
  required final VoidCallback? onAdd,
  required final VoidCallback? onRemove,
  required final VoidCallback onShuffle,
}) extends StatelessWidget {
  static const double _height = 50;
  static const double _inset = 3;
  static const double _controlsWidth = 6 + 44 + 2 + 44 + 2 + 44 + 3;

  void _selectAt(double localDx, double stripWidth) {
    if (stripWidth <= 0 || palette.isEmpty) return;
    final fraction = (localDx / stripWidth).clamp(0.0, 0.9999);
    onSelect((fraction * palette.length).floor());
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      height: _height,
      padding: const EdgeInsets.all(_inset),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stripWidth = constraints.maxWidth - _controlsWidth;
          return Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(13),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (details) =>
                        _selectAt(details.localPosition.dx, stripWidth),
                    onHorizontalDragStart: (details) =>
                        _selectAt(details.localPosition.dx, stripWidth),
                    onHorizontalDragUpdate: (details) =>
                        _selectAt(details.localPosition.dx, stripWidth),
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (int i = 0; i < palette.length; i++)
                            Expanded(
                              child: Semantics(
                                button: true,
                                selected: i == selectedIndex,
                                label:
                                    'Select swatch ${i + 1}, ${palette[i].hex}',
                                onTap: () => onSelect(i),
                                child: _Swatch(
                                  color: palette[i].color,
                                  isSelected: i == selectedIndex,
                                  gapBefore:
                                      i > 0 &&
                                      (i == selectedIndex ||
                                          i - 1 == selectedIndex),
                                  gapAfter:
                                      i < palette.length - 1 &&
                                      (i == selectedIndex ||
                                          i + 1 == selectedIndex),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              StudioIconButton(
                icon: const Icon(Icons.add_rounded),
                tooltip: 'Add swatch',
                onTap: onAdd == null
                    ? null
                    : () {
                        HapticFeedback.selectionClick();
                        onAdd!();
                      },
              ),
              const SizedBox(width: 2),
              StudioIconButton(
                icon: const Icon(Icons.remove_rounded),
                tooltip: 'Remove selected swatch',
                onTap: onRemove == null
                    ? null
                    : () {
                        HapticFeedback.selectionClick();
                        onRemove!();
                      },
              ),
              const SizedBox(width: 2),
              StudioIconButton(
                icon: const Icon(Icons.shuffle_rounded),
                tooltip: 'Shuffle palette (Space)',
                onTap: onShuffle,
              ),
              const SizedBox(width: 3),
            ],
          );
        },
      ),
    );
  }
}

/// One color of the palette strip.
///
/// A gap opens on each side that borders the selected color, and the
/// corners beside a gap are rounded.
class const _Swatch({
  required final Color color,
  required final bool isSelected,
  required final bool gapBefore,
  required final bool gapAfter,
}) extends StatelessWidget {
  static const double _halfGap = 1.5;
  static const Radius _chipCorner = Radius.circular(10);
  static const Radius _neighbourCorner = Radius.circular(5);

  @override
  Widget build(BuildContext context) {
    final corner = isSelected ? _chipCorner : _neighbourCorner;
    return AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      margin: EdgeInsets.only(
        left: gapBefore ? _halfGap : 0,
        right: gapAfter ? _halfGap : 0,
      ),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.horizontal(
          left: gapBefore || isSelected ? corner : Radius.zero,
          right: gapAfter || isSelected ? corner : Radius.zero,
        ),
      ),
    );
  }
}

/// Asks for a color as hex, rgb() or oklch(), previewing it while typing.
class const _ColorEntryDialog({required final StudioColor current})
    extends StatefulWidget {
  @override
  State<_ColorEntryDialog> createState() => _ColorEntryDialogState();
}

class _ColorEntryDialogState extends State<_ColorEntryDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.current.hex,
  );
  late Color? _preview = widget.current.color;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    if (_preview != null) Navigator.of(context).pop(_preview);
  }

  @override
  Widget build(BuildContext context) {
    final shown = _preview ?? widget.current.color;
    return AlertDialog(
      title: Text(
        'Enter a color',
        style: studioDisplayStyle(context, fontSize: 30),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            height: 72,
            decoration: BoxDecoration(
              color: shown,
              borderRadius: BorderRadius.circular(16),
            ),
            alignment: Alignment.center,
            child: Text(
              _preview == null ? 'Not a color yet' : colorToHex(shown),
              style: studioMonoStyle(
                context,
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: contrastingTextColor(shown),
              ),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            autofocus: true,
            style: studioMonoStyle(context, fontSize: 15),
            decoration: const InputDecoration(
              helperText: 'Hex, rgb(), oklch(), hsl() or hsluv()',
              hintText: '#3B82F6',
              border: OutlineInputBorder(),
            ),
            onChanged: (value) {
              setState(() => _preview = parseColorInput(value));
            },
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _preview == null ? null : _submit,
          child: const Text('Use color'),
        ),
      ],
    );
  }
}
