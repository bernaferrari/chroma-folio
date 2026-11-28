import 'dart:math' as math;

import 'package:hsluv/hsluvcolor.dart';
import 'package:material_ui/material_ui.dart';

import 'studio_color.dart';

// The first swatch leads each palette and is selected when it is applied.
// [background] is the swatch a preview of the palette is painted on.
const studioStarterPalettes =
    <({String name, String shelf, int background, List<Color> colors})>[
      (
        name: 'Riso Club',
        shelf: 'Loud',
        background: 6,
        colors: [
          Color(0xFFFF48B0),
          Color(0xFFFFE800),
          Color(0xFF0078BF),
          Color(0xFFFF6C2F),
          Color(0xFF00A95C),
          Color(0xFF765BA7),
          Color(0xFFF3EDE2),
          Color(0xFF1C1C1C),
        ],
      ),
      (
        name: 'Cutouts',
        shelf: 'Loud',
        background: 5,
        colors: [
          Color(0xFF2346B8),
          Color(0xFFF2B807),
          Color(0xFFE2492F),
          Color(0xFF1F8A5B),
          Color(0xFFF4A7B9),
          Color(0xFFF5EEDC),
        ],
      ),
      (
        name: 'Neon Arcade',
        shelf: 'Loud',
        background: 1,
        colors: [
          Color(0xFFFF2E88),
          Color(0xFF2B1B5E),
          Color(0xFFFF9E3D),
          Color(0xFF00D1C1),
          Color(0xFF7B5CFF),
          Color(0xFFFFE66D),
        ],
      ),
      (
        name: 'Bauhaus',
        shelf: 'Loud',
        background: 4,
        colors: [
          Color(0xFFD62828),
          Color(0xFFF7B801),
          Color(0xFF1D4E89),
          Color(0xFF111111),
          Color(0xFFF1EDE4),
        ],
      ),
      (
        name: 'Citrus Stand',
        shelf: 'Fresh',
        background: 4,
        colors: [
          Color(0xFFFF7A00),
          Color(0xFFFFD23F),
          Color(0xFFB5D33D),
          Color(0xFF1F7A4D),
          Color(0xFFFFF4D6),
        ],
      ),
      (
        name: 'Bubblegum',
        shelf: 'Fresh',
        background: 3,
        colors: [
          Color(0xFFFF7EB6),
          Color(0xFF7FD6FF),
          Color(0xFFFFE07A),
          Color(0xFF3B2C5E),
        ],
      ),
      (
        name: 'Wildflower',
        shelf: 'Fresh',
        background: 7,
        colors: [
          Color(0xFFE94F64),
          Color(0xFFF6C445),
          Color(0xFF7A3E9D),
          Color(0xFF3F7CC7),
          Color(0xFFF49AC1),
          Color(0xFFA7C957),
          Color(0xFF4E7D3A),
          Color(0xFFFFF4E3),
        ],
      ),
      (
        name: 'Deep Sea',
        shelf: 'Fresh',
        background: 1,
        colors: [
          Color(0xFF00BFA6),
          Color(0xFF071A2C),
          Color(0xFF3A5BFF),
          Color(0xFFB76CFF),
          Color(0xFFFF5DA2),
          Color(0xFFD5FFF4),
        ],
      ),
      (
        name: 'Matcha',
        shelf: 'Calm',
        background: 2,
        colors: [
          Color(0xFF7A9A3A),
          Color(0xFFE8622E),
          Color(0xFFF3E6C8),
          Color(0xFF2F4858),
          Color(0xFFD9A441),
          Color(0xFF3B2A24),
        ],
      ),
      (
        name: 'Harvest',
        shelf: 'Calm',
        background: 5,
        colors: [
          Color(0xFFD9622B),
          Color(0xFFE8A33D),
          Color(0xFF8C2F1B),
          Color(0xFF6B7F3A),
          Color(0xFF7A1F3D),
          Color(0xFFF5E6CC),
        ],
      ),
      (
        name: 'Signal',
        shelf: 'Calm',
        background: 3,
        colors: [
          Color(0xFFFF4F1F),
          Color(0xFF1A1C22),
          Color(0xFF8A8F99),
          Color(0xFFF4F3EF),
        ],
      ),
      (
        name: 'Fjord',
        shelf: 'Calm',
        background: 5,
        colors: [
          Color(0xFF3D7EA6),
          Color(0xFF1B3A4B),
          Color(0xFF9BD1E5),
          Color(0xFFE07A5F),
          Color(0xFFF2CC8F),
          Color(0xFFF4F1EA),
        ],
      ),
    ];

/// Chooses a curated starter palette for a new studio.
List<StudioColor> defaultStudioPalette({math.Random? random}) =>
    studioStarterPaletteAt(random?.nextInt(studioStarterPalettes.length) ?? 0);

List<StudioColor> studioStarterPaletteAt(int index) =>
    studioStarterPalettes[index].colors.map(StudioColor.fromColor).toList();

const maxStudioPaletteLength = 8;

/// Generates a fresh, perceptually balanced palette seeded from a base hue.
List<StudioColor> generateHarmoniousPalette(
  double seedHue, {
  int count = maxStudioPaletteLength,
}) {
  assert(count > 0 && count <= maxStudioPaletteLength);
  final rng = math.Random();
  final baseL = 56.0 + rng.nextDouble() * 10.0;
  final baseS = 78.0 + rng.nextDouble() * 18.0;
  final offsets = [0.0, 32.0, 145.0, 180.0, 215.0, 275.0, 60.0, 15.0];
  final lightnesses = [
    baseL,
    (baseL + 12).clamp(25.0, 88.0),
    baseL,
    (baseL - 6).clamp(20.0, 85.0),
    (baseL + 16).clamp(25.0, 88.0),
    (baseL - 12).clamp(20.0, 85.0),
    92.0,
    18.0,
  ];
  final saturations = [
    baseS,
    baseS,
    baseS,
    baseS * 0.9,
    baseS * 0.85,
    baseS,
    22.0,
    24.0,
  ];

  return [
    for (int i = 0; i < count; i++)
      StudioColor.fromHsluv(
        HSLuvColor.fromHSL(
          (seedHue + offsets[i]) % 360.0,
          saturations[i].clamp(0.0, 100.0),
          lightnesses[i].clamp(0.0, 100.0),
        ),
      ),
  ];
}
