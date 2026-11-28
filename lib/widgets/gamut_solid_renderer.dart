part of '../screens/gamut_solid_screen.dart';

/// Looks at the solid from slightly above, turned by [yaw] around its axis.
class _Camera({
  required final double yaw,
  required Size size,
  required double zoom,
}) {
  /// Distance from the axis to the widest point of a solid.
  static const double radius = 0.55;
  static const double _pitch = 0.5;
  static final double _sinPitch = math.sin(_pitch);
  static final double _cosPitch = math.cos(_pitch);

  final Offset centre = size.center(Offset.zero);
  final double scale =
      math.max(1, math.min(size.width / 1.3, size.height / 1.65)) * zoom;

  /// The yaw that brings [hue] to the front.
  static double yawFacing(double hue) => hue * math.pi / 180 - math.pi / 2;

  static double _height(double lightnessPct) => lightnessPct / 100 - 0.5;

  /// Screen position of the point at [hue], [distance] from
  /// the axis, at [lightnessPct].
  (double, double) project(double hue, double distance, double lightnessPct) {
    final angle = hue * math.pi / 180 - yaw;
    final across = distance * math.cos(angle);
    final towards = distance * math.sin(angle);
    final up = _height(lightnessPct);
    return (
      centre.dx + scale * across,
      centre.dy + scale * (towards * _sinPitch - up * _cosPitch),
    );
  }

  /// Hue and distance from the axis of the point seen at [position] on the
  /// level of [lightnessPct].
  (double, double) onLevel(Offset position, double lightnessPct) {
    final across = (position.dx - centre.dx) / scale;
    final towards =
        ((position.dy - centre.dy) / scale +
            _height(lightnessPct) * _cosPitch) /
        _sinPitch;
    final hue = (math.atan2(towards, across) + yaw) * 180 / math.pi;
    return (
      (hue % 360 + 360) % 360,
      math.sqrt(across * across + towards * towards),
    );
  }

  /// Finds the closest point along the projected slice outline.
  double nearestRimHue(
    Offset position,
    Float32List reach,
    double lightnessPct,
  ) {
    Offset vertex(int column) {
      final (x, y) = project(
        _SolidMesh.hueOf(column),
        reach[column] * radius,
        lightnessPct,
      );
      return Offset(x, y);
    }

    var start = vertex(reach.length - 1);
    var nearest = start;
    var nearestDistanceSquared = (position - start).distanceSquared;
    for (var column = 0; column < reach.length; column++) {
      final end = vertex(column);
      final edge = end - start;
      final lengthSquared = edge.distanceSquared;
      if (lengthSquared > 0) {
        final delta = position - start;
        final t = (delta.dx * edge.dx + delta.dy * edge.dy) / lengthSquared;
        final candidate = start + edge * t.clamp(0.0, 1.0);
        final distanceSquared = (position - candidate).distanceSquared;
        if (distanceSquared < nearestDistanceSquared) {
          nearest = candidate;
          nearestDistanceSquared = distanceSquared;
        }
      }
      start = end;
    }
    return onLevel(nearest, lightnessPct).$1;
  }

  /// Yaw change that makes the front of the solid follow [pixels] sideways.
  double turnFor(double pixels) => pixels / (scale * radius);

  /// Lightness change that makes the cut follow [pixels] downwards.
  double liftFor(double pixels) => -pixels / (scale * _cosPitch) * 100;
}

/// Radial coordinates and opaque vertex colors sampled on a common grid.
class const _GamutSamples(final Float32List reach, final Int32List colors) {
  _GamutSamples lerp(_GamutSamples target, double t) {
    if (identical(this, target)) return this;

    final radii = Float32List(reach.length);
    final blended = Int32List(colors.length);
    for (var i = 0; i < radii.length; i++) {
      radii[i] = reach[i] + (target.reach[i] - reach[i]) * t;
    }
    for (var i = 0; i < blended.length; i++) {
      blended[i] = _mixOpaque(colors[i], target.colors[i], t);
    }
    return _GamutSamples(radii, blended);
  }

  static int _mixOpaque(int from, int to, double t) {
    if (from == to) return from;
    int channel(int shift) {
      final a = (from >> shift) & 0xff;
      final b = (to >> shift) & 0xff;
      return (a + (b - a) * t).round() << shift;
    }

    return 0xff000000 | channel(16) | channel(8) | channel(0);
  }
}

class const _SolidFrame({
  required final _GamutSamples mesh,
  required final _GamutSamples slice,
  required final double lightness,
  required final double markerHue,
  required final double markerReach,
  required final Color markerColor,
}) {
  _SolidFrame lerp(_SolidFrame target, double t) {
    if (t <= 0) return this;
    if (t >= 1) return target;
    final hueDelta = (target.markerHue - markerHue + 540) % 360 - 180;

    return _SolidFrame(
      mesh: mesh.lerp(target.mesh, t),
      slice: slice.lerp(target.slice, t),
      lightness: lightness + (target.lightness - lightness) * t,
      markerHue: (markerHue + hueDelta * t) % 360,
      markerReach: markerReach + (target.markerReach - markerReach) * t,
      markerColor: Color.lerp(markerColor, target.markerColor, t)!,
    );
  }
}

/// The outer gamut sampled on a common hue and lightness grid.
class _SolidMesh._(ColorSpaceMode space) {
  factory of(ColorSpaceMode space) =>
      _cache.putIfAbsent(space, () => _SolidMesh._(space));

  static const int columns = 72;
  static const int rows = 40;
  static final Map<ColorSpaceMode, _SolidMesh> _cache = {};

  final samples = _GamutSamples(
    Float32List((rows + 1) * columns),
    Int32List((rows + 1) * columns),
  );

  this {
    final reach = samples.reach;
    final colors = samples.colors;
    for (var row = 0; row <= rows; row++) {
      for (var column = 0; column < columns; column++) {
        final hue = hueOf(column);
        final lightness = lightnessOf(row);
        final at = row * columns + column;
        final maxChroma = maxChromaAcrossSpace(
          space,
          hue: hue,
          lightnessPct: lightness,
        );
        reach[at] = chromaReach(
          space,
          hue: hue,
          lightnessPct: lightness,
          maxChroma: maxChroma,
        );
        colors[at] = sampleAcrossSpace(
          space,
          hue: hue,
          saturationPct: 100,
          lightnessPct: lightness,
          maxChroma: maxChroma,
        ).toARGB32();
      }
    }
  }

  static double hueOf(int column) => column * 360 / columns;
  static double lightnessOf(int row) => row * 100 / rows;
}

/// The cut face of a solid at one lightness, as rings from the grey axis out
/// to the edge.
class _Slice(final ColorSpaceMode space, final double lightness) {
  static const int rings = 6;

  final samples = _GamutSamples(
    Float32List(_SolidMesh.columns),
    Int32List((rings + 1) * _SolidMesh.columns),
  );

  this {
    final reach = samples.reach;
    final colors = samples.colors;
    for (var column = 0; column < _SolidMesh.columns; column++) {
      final hue = _SolidMesh.hueOf(column);
      final maxChroma = maxChromaAcrossSpace(
        space,
        hue: hue,
        lightnessPct: lightness,
      );
      reach[column] = chromaReach(
        space,
        hue: hue,
        lightnessPct: lightness,
        maxChroma: maxChroma,
      );
      for (var ring = 0; ring <= rings; ring++) {
        colors[ring * _SolidMesh.columns + column] = sampleAcrossSpace(
          space,
          hue: hue,
          saturationPct: ring * 100 / rings,
          lightnessPct: lightness,
          maxChroma: maxChroma,
        ).toARGB32();
      }
    }
  }

  bool matches(ColorSpaceMode space, double lightness) =>
      this.space == space && this.lightness == lightness;
}

class _SolidPainter({
  required Listenable repaint,
  required final Animation<double> spin,
  required final ValueListenable<double> zoom,
  required final Animation<double> progress,
  required final _SolidFrame? from,
  required final _SolidFrame target,
  required final Color cageColor,
}) extends CustomPainter {
  static const int _columns = _SolidMesh.columns;
  static const int _cageRingEvery = 5;
  static const int _cageRibEvery = 6;
  static const double _markerRadius = 13;

  this : super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    final camera = _Camera(yaw: spin.value, size: size, zoom: zoom.value);
    final frame = from?.lerp(target, progress.value) ?? target;
    // Rows of the mesh that sit below the cut.
    final rowsBelow = (frame.lightness / (100 / _SolidMesh.rows)).ceil();

    _paintBelow(canvas, camera, frame, rowsBelow);
    _paintSlice(canvas, camera, frame);
    _paintCage(canvas, camera, frame, rowsBelow);
    _paintMarker(canvas, camera, frame);
  }

  /// The solid from black up to the cut, far faces first.
  void _paintBelow(
    Canvas canvas,
    _Camera camera,
    _SolidFrame frame,
    int rowsBelow,
  ) {
    if (rowsBelow == 0) return;
    final ringCount = rowsBelow + 1;
    final positions = Float32List(ringCount * _columns * 2);
    final colors = Int32List(ringCount * _columns);
    const topColors = _Slice.rings * _columns;
    final mesh = frame.mesh;
    final slice = frame.slice;

    for (var ring = 0; ring < ringCount; ring++) {
      final isCut = ring == rowsBelow;
      final lightness = isCut ? frame.lightness : _SolidMesh.lightnessOf(ring);
      for (var column = 0; column < _columns; column++) {
        final at = ring * _columns + column;
        final (x, y) = camera.project(
          _SolidMesh.hueOf(column),
          (isCut ? slice.reach[column] : mesh.reach[at]) * _Camera.radius,
          lightness,
        );
        positions[at * 2] = x;
        positions[at * 2 + 1] = y;
        colors[at] = isCut ? slice.colors[topColors + column] : mesh.colors[at];
      }
    }

    const angularStep = 2 * math.pi / _columns;
    final front = camera.yaw + math.pi / 2;
    final back = front + math.pi;
    final backColumn =
        (((back / angularStep) - 0.5).round() % _columns) + _columns;

    final indices = Uint16List(rowsBelow * _columns * 6);
    var cursor = 0;
    void writeFace(int ring, int column) {
      final wrapped = column % _columns;
      final next = (wrapped + 1) % _columns;
      final a = ring * _columns + wrapped;
      final b = ring * _columns + next;
      final c = (ring + 1) * _columns + next;
      final d = (ring + 1) * _columns + wrapped;
      indices
        ..[cursor++] = a
        ..[cursor++] = b
        ..[cursor++] = c
        ..[cursor++] = a
        ..[cursor++] = c
        ..[cursor++] = d;
    }

    // A radial mesh has a stable painter order: lower rows first, and within
    // each row the columns farthest from the camera before the front ones.
    for (var ring = 0; ring < rowsBelow; ring++) {
      for (var offset = 0; offset <= _columns ~/ 2; offset++) {
        writeFace(ring, backColumn + offset);
        if (offset > 0 && offset < _columns ~/ 2) {
          writeFace(ring, backColumn - offset);
        }
      }
    }

    canvas.drawVertices(
      ui.Vertices.raw(
        ui.VertexMode.triangles,
        positions,
        colors: colors,
        indices: indices,
      ),
      BlendMode.dst,
      Paint(),
    );
  }

  /// The cut face, grey at the axis and most saturated at the edge.
  void _paintSlice(Canvas canvas, _Camera camera, _SolidFrame frame) {
    const rings = _Slice.rings;
    final slice = frame.slice;
    final positions = Float32List((rings + 1) * _columns * 2);
    final edge = Path();

    for (var ring = 0; ring <= rings; ring++) {
      for (var column = 0; column < _columns; column++) {
        final at = ring * _columns + column;
        final (x, y) = camera.project(
          _SolidMesh.hueOf(column),
          slice.reach[column] * _Camera.radius * ring / rings,
          frame.lightness,
        );
        positions[at * 2] = x;
        positions[at * 2 + 1] = y;
        if (ring != rings) continue;
        if (column == 0) {
          edge.moveTo(x, y);
        } else {
          edge.lineTo(x, y);
        }
      }
    }
    edge.close();

    final indices = Uint16List(rings * _columns * 6);
    var cursor = 0;
    for (var ring = 0; ring < rings; ring++) {
      for (var column = 0; column < _columns; column++) {
        final next = (column + 1) % _columns;
        final a = ring * _columns + column;
        final b = ring * _columns + next;
        final c = (ring + 1) * _columns + next;
        final d = (ring + 1) * _columns + column;
        indices
          ..[cursor++] = a
          ..[cursor++] = b
          ..[cursor++] = c
          ..[cursor++] = a
          ..[cursor++] = c
          ..[cursor++] = d;
      }
    }

    canvas.drawVertices(
      ui.Vertices.raw(
        ui.VertexMode.triangles,
        positions,
        colors: slice.colors,
        indices: indices,
      ),
      BlendMode.dst,
      Paint(),
    );
    canvas.drawPath(
      edge,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.white.withValues(alpha: 0.7),
    );
  }

  /// The part of the solid above the cut, as an open cage.
  void _paintCage(
    Canvas canvas,
    _Camera camera,
    _SolidFrame frame,
    int rowsBelow,
  ) {
    final cage = Path();
    final mesh = frame.mesh;
    final slice = frame.slice;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..strokeJoin = StrokeJoin.round;
    Offset corner(int row, int column) {
      final (x, y) = camera.project(
        _SolidMesh.hueOf(column),
        mesh.reach[row * _columns + column] * _Camera.radius,
        _SolidMesh.lightnessOf(row),
      );
      return Offset(x, y);
    }

    for (var row = rowsBelow; row <= _SolidMesh.rows; row++) {
      final isTop = row == _SolidMesh.rows;
      if (row % _cageRingEvery != 0 && !isTop) continue;
      final aboveCut = _SolidMesh.lightnessOf(row) - frame.lightness;
      if (aboveCut <= 0) continue;
      final ring = [
        for (var column = 0; column < _columns; column++) corner(row, column),
      ];
      if (aboveCut < 4) {
        canvas.drawPath(
          Path()..addPolygon(ring, true),
          paint..color = cageColor.withValues(alpha: 0.14 * aboveCut / 4),
        );
      } else {
        cage.addPolygon(ring, true);
      }
    }
    for (var column = 0; column < _columns; column += _cageRibEvery) {
      final (x, y) = camera.project(
        _SolidMesh.hueOf(column),
        slice.reach[column] * _Camera.radius,
        frame.lightness,
      );
      cage.addPolygon([
        Offset(x, y),
        for (var row = rowsBelow; row <= _SolidMesh.rows; row++)
          if (_SolidMesh.lightnessOf(row) > frame.lightness)
            corner(row, column),
      ], false);
    }

    canvas.drawPath(cage, paint..color = cageColor.withValues(alpha: 0.14));
  }

  /// The picked color, sitting on the cut face.
  void _paintMarker(Canvas canvas, _Camera camera, _SolidFrame frame) {
    final (x, y) = camera.project(
      frame.markerHue,
      frame.markerReach * _Camera.radius,
      frame.lightness,
    );
    final centre = Offset(x, y);
    canvas.drawCircle(
      centre + const Offset(0, 4),
      _markerRadius,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawCircle(centre, _markerRadius, Paint()..color = Colors.white);
    canvas.drawCircle(
      centre,
      _markerRadius - 3,
      Paint()..color = frame.markerColor,
    );
  }

  @override
  bool shouldRepaint(covariant _SolidPainter oldDelegate) {
    return oldDelegate.target != target ||
        oldDelegate.from != from ||
        oldDelegate.cageColor != cageColor;
  }
}
