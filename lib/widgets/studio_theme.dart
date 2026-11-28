import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoSlidingSegmentedControl;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

const studioPhoneBreakpoint = 568.0;

/// Shared styling for the studio's Cupertino segmented controls.
class const StudioSegmentedControl<T extends Object>({
  super.key,
  required final T value,
  required final Map<T, String> labels,
  required final ValueChanged<T> onChanged,
  final Map<T, IconData> icons = const {},
  final bool compact = false,
}) extends StatefulWidget {
  // Match Cupertino's fixed separator ink before mapping the whole control
  // to the studio palette. The separator then disappears at any opacity.
  static const _track = Color(0xFF8E8E93);
  // Keep the light palette inside the filter's range so it preserves the
  // partially covered pixels at the edges of each glyph.
  static const _lightThumb = Color(0xFF9799A3);
  static const _lightSelectedInk = Color(0xFF0B0D16);

  /// Stretches contrast by [gain] and lands [_track] on [trackColor], so
  /// the control's track matches the reels' surface.
  static ColorFilter _filter(double gain, Color trackColor) {
    double offset(double target, double track) => (target - gain * track) * 255;
    return ColorFilter.matrix([
      gain, 0, 0, 0, offset(trackColor.r, _track.r), //
      0, gain, 0, 0, offset(trackColor.g, _track.g),
      0, 0, gain, 0, offset(trackColor.b, _track.b),
      0, 0, 0, 1, 0,
    ]);
  }

  @override
  State<StudioSegmentedControl<T>> createState() =>
      _StudioSegmentedControlState<T>();
}

class _StudioSegmentedControlState<T extends Object>
    extends State<StudioSegmentedControl<T>> {
  final FocusNode _focusNode = FocusNode(debugLabel: 'Segmented control');
  bool _focused = false;

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _select(T key) {
    if (key == widget.value) return;
    HapticFeedback.selectionClick();
    widget.onChanged(key);
  }

  KeyEventResult _handleKey(List<T> keys, KeyEvent event) {
    final key = event.logicalKey;
    // Swallow activation keys while the control owns focus so they cannot
    // fall through to the studio's global shuffle shortcut.
    if (key == LogicalKeyboardKey.space ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      return KeyEventResult.handled;
    }

    final delta = key == LogicalKeyboardKey.arrowRight
        ? 1
        : key == LogicalKeyboardKey.arrowLeft
        ? -1
        : 0;
    if (delta == 0) return KeyEventResult.ignored;
    if (event is KeyUpEvent) return KeyEventResult.handled;
    final current = keys.indexOf(widget.value);
    final next = (current + delta).clamp(0, keys.length - 1);
    if (next != current) _select(keys[next]);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final trackColor = theme.colorScheme.surfaceContainer;
    final isPhone = MediaQuery.sizeOf(context).width < studioPhoneBreakpoint;
    final minHeight = widget.compact ? 30.0 : (isPhone ? 44.0 : 40.0);
    final selectedInk = isDark
        ? Colors.white
        : StudioSegmentedControl._lightSelectedInk;
    // These colors are mapped by the filter to muted label colors.
    final unselectedInk = isDark
        ? const Color(0xFFDDDDDD)
        : const Color(0xFF3E3F47);
    final entries = widget.labels.entries.toList();
    final keys = [for (final entry in entries) entry.key];

    TextStyle labelStyle(bool selected) {
      return (theme.textTheme.labelMedium ?? const TextStyle()).copyWith(
        color: selected ? selectedInk : unselectedInk,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      );
    }

    return Focus(
      focusNode: _focusNode,
      descendantsAreFocusable: false,
      onKeyEvent: (node, event) => _handleKey(keys, event),
      onFocusChange: (focused) => setState(() => _focused = focused),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: _focused
                ? theme.colorScheme.primary.withValues(alpha: 0.7)
                : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: ColorFiltered(
          colorFilter: isDark
              ? StudioSegmentedControl._filter(1.7, trackColor)
              : StudioSegmentedControl._filter(1.6, trackColor),
          child: CupertinoSlidingSegmentedControl<T>(
            groupValue: widget.value,
            proportionalWidth: true,
            backgroundColor: StudioSegmentedControl._track,
            thumbColor: isDark
                ? const Color(0xFF9D9DA2)
                : StudioSegmentedControl._lightThumb,
            onValueChanged: (next) {
              if (next == null || next == widget.value) return;
              HapticFeedback.selectionClick();
              widget.onChanged(next);
            },
            children: {
              for (final entry in entries)
                entry.key: Semantics(
                  button: true,
                  selected: entry.key == widget.value,
                  inMutuallyExclusiveGroup: true,
                  label: entry.value,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minWidth: 24,
                      minHeight: minHeight,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (widget.icons[entry.key] case final icon?) ...[
                          Icon(
                            icon,
                            size: 14,
                            color: entry.key == widget.value
                                ? selectedInk
                                : unselectedInk,
                          ),
                          const SizedBox(width: 5),
                        ],
                        Flexible(
                          child: Text(
                            entry.value,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: labelStyle(entry.key == widget.value),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            },
          ),
        ),
      ),
    );
  }
}

/// Round icon button that works on paper or, with [ink], on a live color.
class const StudioIconButton({
  super.key,

  /// Usually an [Icon]; the button sets its size and color.
  required final Widget icon,
  required final String tooltip,

  /// Null disables the button.
  required final VoidCallback? onTap,

  /// Text color of the surface behind the button, when it is not paper.
  final Color? ink,
  final bool selected = false,
}) extends StatefulWidget {
  @override
  State<StudioIconButton> createState() => _StudioIconButtonState();
}

class _StudioIconButtonState extends State<StudioIconButton> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final ink = widget.ink ?? Theme.of(context).colorScheme.onSurface;
    final enabled = widget.onTap != null;
    final fill = !enabled
        ? 0.0
        : widget.selected
        ? 0.22
        : _pressed
        ? 0.18
        : _hovered
        ? 0.12
        : 0.07;

    return Tooltip(
      message: widget.tooltip,
      waitDuration: const Duration(milliseconds: 400),
      child: Semantics(
        button: true,
        enabled: enabled,
        label: widget.tooltip,
        child: MouseRegion(
          cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: InkResponse(
            canRequestFocus: enabled,
            customBorder: const CircleBorder(),
            splashFactory: NoSplash.splashFactory,
            highlightColor: Colors.transparent,
            hoverColor: Colors.transparent,
            focusColor: ink.withValues(alpha: 0.16),
            onHover: enabled
                ? (hovered) => setState(() => _hovered = hovered)
                : null,
            onHighlightChanged: enabled
                ? (pressed) => setState(() => _pressed = pressed)
                : null,
            onTap: widget.onTap,
            child: SizedBox.square(
              dimension: 44,
              child: Center(
                child: AnimatedScale(
                  scale: _pressed ? 0.92 : 1.0,
                  duration: const Duration(milliseconds: 120),
                  curve: Curves.easeOutCubic,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 120),
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: ink.withValues(alpha: fill),
                      shape: BoxShape.circle,
                    ),
                    child: IconTheme.merge(
                      data: IconThemeData(
                        size: 18,
                        color: ink.withValues(alpha: enabled ? 0.86 : 0.26),
                      ),
                      child: widget.icon,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Editorial serif display typography inspired by Moleskine Timepage & Paper.
TextStyle studioDisplayStyle(
  BuildContext context, {
  double? fontSize,
  FontWeight fontWeight = FontWeight.w400,
  FontStyle fontStyle = FontStyle.normal,
  double? height,
  double? letterSpacing,
  Color? color,
}) {
  final effectiveColor = color ?? Theme.of(context).colorScheme.onSurface;
  return TextStyle(
    fontFamily: 'InstrumentSerif',
    fontSize: fontSize,
    fontWeight: fontWeight,
    fontStyle: fontStyle,
    height: height,
    letterSpacing: letterSpacing,
    color: effectiveColor,
  );
}

TextStyle studioMonoStyle(
  BuildContext context, {
  double? fontSize,
  FontWeight fontWeight = FontWeight.w500,
  Color? color,
}) {
  final effectiveColor = color ?? Theme.of(context).colorScheme.onSurface;
  return TextStyle(
    fontFamily: 'JetBrainsMono',
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: effectiveColor,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
}

ThemeData buildStudioTheme(Brightness brightness, Color seedColor) {
  final isDark = brightness == Brightness.dark;
  final baseScheme = ColorScheme.fromSeed(
    seedColor: seedColor,
    brightness: brightness,
    dynamicSchemeVariant: DynamicSchemeVariant.neutral,
  );

  // Archival warm paper in light mode; velvety obsidian charcoal in dark mode.
  final scheme = isDark
      ? baseScheme.copyWith(
          surface: const Color(0xFF0C0D10),
          surfaceContainerLowest: const Color(0xFF08090B),
          surfaceContainerLow: const Color(0xFF12141A),
          surfaceContainer: const Color(0xFF181A22),
          surfaceContainerHigh: const Color(0xFF20232D),
          surfaceContainerHighest: const Color(0xFF282B37),
          onSurface: const Color(0xFFF3F1EC),
          onSurfaceVariant: const Color(0xFF9EA0A8),
        )
      : baseScheme.copyWith(
          surface: const Color(0xFFF6F4EE),
          surfaceContainerLowest: Colors.white,
          surfaceContainerLow: const Color(0xFFFCFAF5),
          surfaceContainer: const Color(0xFFEFECE4),
          surfaceContainerHigh: const Color(0xFFE6E2D8),
          onSurface: const Color(0xFF191918),
          onSurfaceVariant: const Color(0xFF6B6A66),
        );

  final baseText = isDark
      ? ThemeData.dark().textTheme
      : ThemeData.light().textTheme;
  final resolvedTextTheme = baseText.apply(fontFamily: 'PlusJakartaSans');

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    textTheme: resolvedTextTheme,
    scaffoldBackgroundColor: scheme.surface,
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: isDark ? 0.22 : 0.36),
        ),
      ),
    ),
  );
}

Future<void> copyWithFeedback(
  BuildContext context,
  String value, {
  String? label,
}) async {
  HapticFeedback.selectionClick();
  await Clipboard.setData(ClipboardData(text: value));
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          label != null ? 'Copied $label' : 'Copied $value',
          style: const TextStyle(fontWeight: FontWeight.w500),
        ),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 1400),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
}
