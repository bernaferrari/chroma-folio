import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../blocs/studio_cubit.dart';
import '../models/color_spaces.dart';
import '../widgets/channel_reel.dart';
import '../widgets/studio_theme.dart';

part '../widgets/gamut_solid_renderer.dart';

/// The active color space as a solid: every color it can make, with hue
/// around the axis, lightness up it and saturation outwards.
///
/// The solid is cut open at the picked lightness. Drag sideways to turn it,
/// drag on the cut face to pick a hue and saturation, and move the cut with
/// the lightness reel beside it or by dragging up or down off the cut face.
class const GamutSolidScreen({super.key}) extends StatefulWidget {
  @override
  State<GamutSolidScreen> createState() => _GamutSolidScreenState();
}

enum _Grab { undecided, turn, lift, pick }

class _GamutSolidScreenState extends State<GamutSolidScreen>
    with TickerProviderStateMixin {
  static const double _decideAfter = 6;
  static const double _spinFriction = 0.03;
  static const double _pickSlack = 1.08;
  static const double _levelReelWidth = 60;

  late final AnimationController _spin;
  late final AnimationController _zoom;
  late final AnimationController _morph;
  late final Animation<double> _progress;
  late final Listenable _repaint;
  final _pointers = <int>{};
  bool _pinched = false;
  double _zoomAtScaleStart = 1;
  Offset? _pointerStart;
  late _SolidFrame _targetFrame;
  _SolidFrame? _fromFrame;
  late ColorSpaceMode _space;
  late int _shuffleRevision;
  final _grab = ValueNotifier(_Grab.undecided);
  Offset _lastFocalPoint = Offset.zero;
  Size _size = Size.zero;
  final Map<ColorSpaceMode, _Slice> _slices = {};

  StudioCubit get _cubit => context.read<StudioCubit>();

  @override
  void initState() {
    super.initState();
    final state = _cubit.state;
    final hue = state.activeColor.channelsFor(state.activeSpace)[0].value;
    _space = state.activeSpace;
    _shuffleRevision = state.shuffleRevision;
    _targetFrame = _frameFor(state);
    _spin = AnimationController.unbounded(
      vsync: this,
      value: _Camera.yawFacing(hue),
    );
    _zoom = AnimationController(
      vsync: this,
      value: 1,
      lowerBound: 0.65,
      upperBound: 2.6,
    );
    _morph = AnimationController(vsync: this, value: 1);
    _progress = _morph.drive(CurveTween(curve: Curves.easeInOutCubic));
    _repaint = Listenable.merge([_spin, _morph, _zoom]);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) _finishMorph();
  }

  @override
  void dispose() {
    _spin.dispose();
    _morph.dispose();
    _zoom.dispose();
    _grab.dispose();
    super.dispose();
  }

  _Camera get _camera =>
      _Camera(yaw: _spin.value, size: _size, zoom: _zoom.value);

  _SolidFrame _frameFor(StudioState state) {
    final space = state.activeSpace;
    final channels = state.activeColor.channelsFor(space);
    final hue = channels[0].value;
    final lightness = channels[2].value;
    final cached = _slices[space];
    final slice = cached != null && cached.matches(space, lightness)
        ? cached
        : _slices[space] = _Slice(space, lightness);
    return _SolidFrame(
      mesh: _SolidMesh.of(space).samples,
      slice: slice.samples,
      lightness: lightness,
      markerHue: hue,
      markerReach:
          chromaReach(space, hue: hue, lightnessPct: lightness) *
          channels[1].value /
          100,
      markerColor: state.activeColor.color,
    );
  }

  static bool _frameChanged(StudioState previous, StudioState next) =>
      previous.activeColor != next.activeColor ||
      previous.activeSpace != next.activeSpace ||
      previous.shuffleRevision != next.shuffleRevision;

  void _updateFrame(StudioState state) {
    final switchedSpace = _space != state.activeSpace;
    final shuffled = _shuffleRevision != state.shuffleRevision;
    _space = state.activeSpace;
    _shuffleRevision = state.shuffleRevision;

    final from = _fromFrame;
    final previousTarget = _targetFrame;
    _targetFrame = _frameFor(state);
    if (MediaQuery.disableAnimationsOf(context) ||
        !(switchedSpace || shuffled)) {
      _finishMorph();
      return;
    }

    // Retarget from the visible shape when the user switches mid-transition.
    _fromFrame = from?.lerp(previousTarget, _progress.value) ?? previousTarget;
    _morph
      ..duration = Duration(milliseconds: switchedSpace ? 300 : 220)
      ..forward(from: 0);
  }

  void _finishMorph() {
    if (_fromFrame == null) return;
    _fromFrame = null;
    _morph.value = 1;
  }

  void _handleScroll(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || event.scrollDelta.dy == 0) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      _zoom.value *= math.exp(-event.scrollDelta.dy / 420);
    });
  }

  /// The shortest turn that faces the active hue again.
  double get _turnToReset {
    final state = _cubit.state;
    final hue = state.activeColor.channelsFor(state.activeSpace)[0].value;
    final yaw = _Camera.yawFacing(hue);
    return (yaw - _spin.value + math.pi) % (2 * math.pi) - math.pi;
  }

  bool get _viewIsReset =>
      _turnToReset.abs() < 1e-3 && (_zoom.value - 1).abs() < 1e-3;

  void _resetView() {
    final turn = _turnToReset;
    if (MediaQuery.disableAnimationsOf(context)) {
      _spin.value += turn;
      _zoom.value = 1;
      return;
    }

    const duration = Duration(milliseconds: 260);
    const curve = Curves.easeInOutCubic;
    _spin.animateTo(_spin.value + turn, duration: duration, curve: curve);
    _zoom.animateTo(1, duration: duration, curve: curve);
  }

  /// Picks under [position], or follows the rim during an active color drag.
  StudioColor? _colorOnSlice(Offset position, {bool followRim = false}) {
    final state = _cubit.state;
    final space = state.activeSpace;
    final lightness = state.activeColor.channelsFor(space)[2].value;
    final camera = _camera;
    var (hue, distance) = camera.onLevel(position, lightness);
    final reach = chromaReach(space, hue: hue, lightnessPct: lightness);
    if (reach <= 1e-4) return null;
    var share = distance / (reach * _Camera.radius);
    if (followRim && share > 1) {
      hue = camera.nearestRimHue(position, _targetFrame.slice.reach, lightness);
      share = 1;
    } else if (share > _pickSlack) {
      return null;
    }
    return state.activeColor.withSpaceSample(
      space,
      hue: share <= 1e-4 ? state.activeColor.channelsFor(space)[0].value : hue,
      saturationPct: share * 100,
      lightnessPct: lightness,
    );
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (_pointers.isEmpty) {
      _pointerStart = event.localPosition;
      _pinched = false;
    } else {
      // Keep the rest of this gesture from editing the cut face.
      _pinched = true;
    }
    _pointers.add(event.pointer);
  }

  void _releasePointer(PointerEvent event) {
    _pointers.remove(event.pointer);
    if (_pointers.isEmpty) _pointerStart = null;
  }

  void _handleScaleStart(ScaleStartDetails details) {
    _spin.stop();
    _zoom.stop();
    _zoomAtScaleStart = _zoom.value;
    _pinched = _pinched || details.pointerCount > 1;
    if (_pinched) return;

    _finishMorph();
    final start = _pointerStart ?? details.localFocalPoint;
    _lastFocalPoint = start;
    final color = _colorOnSlice(start);
    if (color == null) {
      _grab.value = _Grab.undecided;
      return;
    }
    _grab.value = _Grab.pick;
    _cubit.beginScrub();
    _cubit.setActiveColor(color, recordHistory: false);
  }

  void _handleScaleUpdate(ScaleUpdateDetails details) {
    if (details.pointerCount > 1) {
      _zoom.value = _zoomAtScaleStart * details.scale;
      return;
    }
    if (_pinched) return;

    final delta = details.localFocalPoint - _lastFocalPoint;
    if (_grab.value == _Grab.undecided) {
      if (delta.distance < _decideAfter) return;
      if (delta.dx.abs() >= delta.dy.abs()) {
        _grab.value = _Grab.turn;
      } else {
        _grab.value = _Grab.lift;
        _cubit.beginScrub();
      }
    }
    _lastFocalPoint = details.localFocalPoint;
    switch (_grab.value) {
      case _Grab.undecided:
        break;
      case _Grab.turn:
        _spin.value += _camera.turnFor(delta.dx);
      case _Grab.lift:
        final state = _cubit.state;
        final lightness = state.activeColor
            .channelsFor(state.activeSpace)[2]
            .value;
        _cubit.scrubChannel(
          2,
          (lightness + _camera.liftFor(delta.dy)).clamp(0.0, 100.0),
        );
      case _Grab.pick:
        final color = _colorOnSlice(details.localFocalPoint, followRim: true);
        if (color != null) _cubit.setActiveColor(color, recordHistory: false);
    }
  }

  void _handleScaleEnd(ScaleEndDetails details) {
    if (_grab.value == _Grab.turn &&
        details.pointerCount == 0 &&
        !MediaQuery.disableAnimationsOf(context)) {
      _spin.animateWith(
        FrictionSimulation(
          _spinFriction,
          _spin.value,
          _camera.turnFor(details.velocity.pixelsPerSecond.dx),
        ),
      );
    }
    if (_grab.value == _Grab.lift || _grab.value == _Grab.pick) {
      _cubit.endScrub();
    }
    _grab.value = _Grab.undecided;
  }

  void _handleTapUp(TapUpDetails details) {
    if (_pinched) return;
    _finishMorph();
    final color = _colorOnSlice(details.localPosition);
    if (color != null) _cubit.setActiveColor(color);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return BlocConsumer<StudioCubit, StudioState>(
      buildWhen: _frameChanged,
      listenWhen: _frameChanged,
      listener: (_, state) => _updateFrame(state),
      builder: (context, state) {
        final space = state.activeSpace;
        final channels = state.activeColor.channelsFor(space);
        final lightness = channels[2].value;

        final solid = LayoutBuilder(
          builder: (context, constraints) {
            _size = constraints.biggest;
            return ClipRect(
              child: Listener(
                onPointerSignal: _handleScroll,
                onPointerDown: _handlePointerDown,
                onPointerUp: _releasePointer,
                onPointerCancel: _releasePointer,
                child: MouseRegion(
                  cursor: SystemMouseCursors.grab,
                  child: GestureDetector(
                    key: const ValueKey<String>('gamut_solid_canvas'),
                    behavior: HitTestBehavior.opaque,
                    dragStartBehavior: DragStartBehavior.down,
                    onScaleStart: _handleScaleStart,
                    onScaleUpdate: _handleScaleUpdate,
                    onScaleEnd: _handleScaleEnd,
                    onTapUp: _handleTapUp,
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: _SolidPainter(
                        repaint: _repaint,
                        spin: _spin,
                        zoom: _zoom,
                        progress: _progress,
                        from: _fromFrame,
                        target: _targetFrame,
                        cageColor: scheme.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                children: [
                  Text(
                    space.label,
                    style: studioDisplayStyle(
                      context,
                      fontSize: 24,
                      height: 1.0,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${channels[2].name.toLowerCase()} ${lightness.round()}',
                    style: studioMonoStyle(
                      context,
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Shortcuts(
                    shortcuts: const {
                      SingleActivator(LogicalKeyboardKey.space):
                          ActivateIntent(),
                    },
                    child: ListenableBuilder(
                      listenable: Listenable.merge([_spin, _zoom]),
                      builder: (context, _) => IconButton(
                        tooltip: 'Reset view',
                        onPressed: _viewIsReset ? null : _resetView,
                        icon: const Icon(Icons.fit_screen_outlined, size: 19),
                        color: scheme.onSurfaceVariant,
                        style: IconButton.styleFrom(
                          minimumSize: const Size.square(44),
                          visualDensity: VisualDensity.standard,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: RepaintBoundary(
                      key: const ValueKey('gamut_solid_viewport'),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          solid,
                          Positioned(
                            left: 6,
                            bottom: 6,
                            right: 6,
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: ValueListenableBuilder<_Grab>(
                                valueListenable: _grab,
                                builder: (context, grab, _) =>
                                    _SolidDragIndicator(
                                      channel: channels[2].name,
                                      level: lightness.round(),
                                      grab: grab,
                                      yaw: _spin,
                                      resetYaw: _Camera.yawFacing(
                                        channels[0].value,
                                      ),
                                    ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: _levelReelWidth,
                    child: ChannelReel(
                      descriptor: channels[2],
                      space: space,
                      activeColor: state.activeColor,
                      showReadout: false,
                      onScrubStart: _cubit.beginScrub,
                      onScrubUpdate: (value) => _cubit.scrubChannel(2, value),
                      onScrubEnd: _cubit.endScrub,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 8, _levelReelWidth + 12, 0),
              child: Row(
                children: [
                  for (final channel in channels.take(2)) ...[
                    if (channel.index == 1) const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Tooltip(
                            message: 'Type a value',
                            waitDuration: const Duration(milliseconds: 500),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () async {
                                final value = await showChannelExactValueDialog(
                                  context,
                                  channel,
                                );
                                if (value == null) return;
                                _cubit
                                  ..beginScrub()
                                  ..scrubChannel(channel.index, value)
                                  ..endScrub();
                              },
                              child: SizedBox(
                                height: 32,
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    '${channel.name} ${channel.formattedValue}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: studioMonoStyle(
                                      context,
                                      fontSize: 11,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          SizedBox(
                            height: _levelReelWidth,
                            child: ChannelReel(
                              key: ValueKey('solid_${channel.index}_reel'),
                              axis: Axis.horizontal,
                              descriptor: channel,
                              space: space,
                              activeColor: state.activeColor,
                              showReadout: false,
                              onScrubStart: _cubit.beginScrub,
                              onScrubUpdate: (value) =>
                                  _cubit.scrubChannel(channel.index, value),
                              onScrubEnd: _cubit.endScrub,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Labels the active drag without taking input away from the canvas.
class const _SolidDragIndicator({
  required final String channel,
  required final int level,
  required final _Grab grab,
  required final ValueListenable<double> yaw,
  required final double resetYaw,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final icon = switch (grab) {
      _Grab.turn => Icons.swap_horiz_rounded,
      _Grab.lift => Icons.swap_vert_rounded,
      _ => null,
    };
    final style = studioMonoStyle(
      context,
      fontSize: 11,
      color: scheme.onSurface,
    );
    Widget readout(String label) =>
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: style);

    return IgnorePointer(
      child: ExcludeSemantics(
        child: AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 110),
          child: icon == null
              ? const SizedBox.shrink()
              : DecoratedBox(
                  key: ValueKey(grab),
                  decoration: BoxDecoration(
                    color: scheme.surface.withValues(alpha: 0.96),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, size: 16, color: scheme.primary),
                        const SizedBox(width: 6),
                        Flexible(
                          child: grab == _Grab.turn
                              ? ValueListenableBuilder<double>(
                                  valueListenable: yaw,
                                  builder: (context, angle, _) {
                                    final degrees =
                                        ((angle - resetYaw) * 180 / math.pi)
                                            .round() %
                                        360;
                                    return readout('Rotation $degrees°');
                                  },
                                )
                              : readout('$channel $level'),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}
