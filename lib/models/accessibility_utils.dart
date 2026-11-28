import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/services.dart' show rootBundle;
import 'package:hsluv/hsluvcolor.dart';
import 'package:material_ui/material_ui.dart';

import 'color_spaces.dart' show hsluvToColor;

/// Standard WCAG 2.1 contrast ratio between [a] and [b] in [1.0 .. 21.0].
double wcagContrastRatio(Color a, Color b) {
  final lumA = a.computeLuminance();
  final lumB = b.computeLuminance();
  final lighter = math.max(lumA, lumB);
  final darker = math.min(lumA, lumB);
  return (lighter + 0.05) / (darker + 0.05);
}

/// Returns crisp foreground text color (near-black or near-white) with optimal contrast.
Color contrastingTextColor(Color bg) {
  const dark = Color(0xFF0B0F19);
  const light = Color(0xFFF8FAFC);
  return wcagContrastRatio(bg, dark) >= wcagContrastRatio(bg, light)
      ? dark
      : light;
}

/// Solves for the nearest [HSLuvColor] lightness that achieves [targetRatio]
/// against [foreground] while preserving hue and saturation.
HSLuvColor? solveHsluvForContrast(
  HSLuvColor source,
  Color foreground,
  double targetRatio,
) {
  if (wcagContrastRatio(hsluvToColor(source), foreground) >= targetRatio) {
    return source;
  }

  HSLuvColor? search(bool lighter) {
    final edge = source.withLightness(lighter ? 100 : 0);
    if (wcagContrastRatio(hsluvToColor(edge), foreground) < targetRatio) {
      return null;
    }
    var low = lighter ? source.lightness : 0.0;
    var high = lighter ? 100.0 : source.lightness;
    for (int i = 0; i < 28; i++) {
      final mid = (low + high) * 0.5;
      final ratio = wcagContrastRatio(
        hsluvToColor(source.withLightness(mid)),
        foreground,
      );
      final passes = ratio >= targetRatio;
      if (passes == lighter) {
        high = mid;
      } else {
        low = mid;
      }
    }
    return source.withLightness(lighter ? high : low);
  }

  final darker = search(false);
  final lighter = search(true);
  if (darker == null) return lighter;
  if (lighter == null) return darker;
  final darkerDistance = source.lightness - darker.lightness;
  final lighterDistance = lighter.lightness - source.lightness;
  return darkerDistance <= lighterDistance ? darker : lighter;
}

/// Cached lookup against `assets/colornames.json`.
class ColorNameLookup._() {
  static const _binsPerChannel = 16;
  static const _binShift = 4; // 256 / 16
  static const _maxCacheEntries = 4096;

  static List<({String name, int r, int g, int b})>? _entries;
  static Map<int, List<int>>? _bins;
  static final Map<int, String?> _cache = {};
  static Future<void>? _loading;

  static Future<void> ensureLoaded() {
    if (_entries != null) return Future.value();
    return _loading ??= _load();
  }

  static List<({String name, int r, int g, int b})> _decodeEntries(String raw) {
    final decoded = json.decode(raw) as List<dynamic>;
    return [
      for (final item in decoded)
        if (item is Map<String, dynamic>)
          () {
            final hex = (item['hex'] as String).replaceFirst('#', '');
            final val = int.parse(hex, radix: 16);
            return (
              name: item['name'] as String,
              r: (val >> 16) & 0xFF,
              g: (val >> 8) & 0xFF,
              b: val & 0xFF,
            );
          }(),
    ];
  }

  static int _binIndex(int channel) =>
      (channel >> _binShift).clamp(0, _binsPerChannel - 1);

  static int _binKey(int r, int g, int b) =>
      (_binIndex(r) << 8) | (_binIndex(g) << 4) | _binIndex(b);

  static Map<int, List<int>> _buildBins(
    List<({String name, int r, int g, int b})> entries,
  ) {
    final bins = <int, List<int>>{};
    for (var i = 0; i < entries.length; i++) {
      final entry = entries[i];
      bins.putIfAbsent(_binKey(entry.r, entry.g, entry.b), () => []).add(i);
    }
    return bins;
  }

  static Future<void> _load() async {
    try {
      final raw = await rootBundle.loadString('assets/colornames.json');
      final entries = await compute(_decodeEntries, raw);
      _entries = entries;
      _bins = _buildBins(entries);
    } catch (_) {
      _entries = const [];
      _bins = const {};
    }
  }

  static int _distance(
    int cr,
    int cg,
    int cb,
    ({String name, int r, int g, int b}) entry,
  ) {
    // Weighted perceptual RGB distance (redmean approximation).
    final dr = cr - entry.r;
    final dg = cg - entry.g;
    final db = cb - entry.b;
    final rMean = (cr + entry.r) >> 1;
    return (((512 + rMean) * dr * dr) >> 8) +
        4 * dg * dg +
        (((767 - rMean) * db * db) >> 8);
  }

  static String? nearestNameSync(Color color) {
    final entries = _entries;
    final bins = _bins;
    if (entries == null || bins == null || entries.isEmpty) return null;

    final cr = (color.r * 255.0).round().clamp(0, 255);
    final cg = (color.g * 255.0).round().clamp(0, 255);
    final cb = (color.b * 255.0).round().clamp(0, 255);
    final packed = (cr << 16) | (cg << 8) | cb;
    if (_cache.containsKey(packed)) return _cache[packed];

    final centerR = _binIndex(cr);
    final centerG = _binIndex(cg);
    final centerB = _binIndex(cb);

    var bestDist = 1 << 30;
    String? bestName;

    void scanCandidates(int radius) {
      for (var br = centerR - radius; br <= centerR + radius; br++) {
        if (br < 0 || br >= _binsPerChannel) continue;
        for (var bg = centerG - radius; bg <= centerG + radius; bg++) {
          if (bg < 0 || bg >= _binsPerChannel) continue;
          for (var bb = centerB - radius; bb <= centerB + radius; bb++) {
            if (bb < 0 || bb >= _binsPerChannel) continue;
            final candidates = bins[(br << 8) | (bg << 4) | bb];
            if (candidates == null) continue;
            for (final index in candidates) {
              final entry = entries[index];
              final dist = _distance(cr, cg, cb, entry);
              if (dist == 0) {
                bestDist = 0;
                bestName = entry.name;
                return;
              }
              if (dist < bestDist) {
                bestDist = dist;
                bestName = entry.name;
              }
            }
          }
        }
      }
    }

    // Nearby names almost always share a neighbouring bin. Widen once for
    // sparse regions, and only fall back to the full table if it is empty.
    scanCandidates(1);
    var candidateCount = bestName == null ? 0 : 1;
    if (bestName == null) {
      scanCandidates(2);
      candidateCount = bestName == null ? 0 : 1;
    }
    if (bestName == null && candidateCount == 0) {
      for (final entry in entries) {
        final dist = _distance(cr, cg, cb, entry);
        if (dist < bestDist) {
          bestDist = dist;
          bestName = entry.name;
        }
      }
    }

    if (_cache.length >= _maxCacheEntries) _cache.remove(_cache.keys.first);
    return _cache[packed] = bestName;
  }
}
