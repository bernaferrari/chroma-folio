import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:equatable/equatable.dart';
import 'package:hsluv/hsluvcolor.dart';
import 'package:material_color_utilities/material_color_utilities.dart';
import 'package:material_ui/material_ui.dart';

import 'color_conversions.dart';
import 'oklch_color.dart';

/// Supported color spaces in the Perceptual Color Studio.
enum ColorSpaceMode {
  hsluv,
  oklch,
  hct,
  hsl,
  hsv;

  String get label => switch (this) {
    ColorSpaceMode.hsluv => 'HSLuv',
    ColorSpaceMode.oklch => 'OKLCH',
    ColorSpaceMode.hct => 'HCT',
    ColorSpaceMode.hsl => 'HSL',
    ColorSpaceMode.hsv => 'HSV',
  };
}

/// Metadata and live value for one channel column in the picker.
class const ChannelDescriptor({
  required final int index,
  required final String name,
  required final String shortName,
  required final double value,
  required final double min,
  required final double max,
  required final String unit,
  required final String formattedValue,
  final String? secondaryLabel,
}) {}

/// Unified color representation preserving channel coordinates across spaces.
class const StudioColor({
  required final Color color,
  required final HSLuvColor hsluv,
  required final OklchColor oklch,
  required final double hctHue,
  required final double hctChroma,

  /// [hctChroma] as a share of the most chroma this hue and tone can reach.
  required final double hctChromaPercent,
  required final double hctTone,
  required final HSLColor hsl,
  required final HSVColor hsv,
}) extends Equatable {
  factory fromColor(Color color) {
    final opaque = color.withValues(alpha: 1.0, colorSpace: ui.ColorSpace.sRGB);
    final hct = Hct.fromInt(opaque.toARGB32());
    return StudioColor(
      color: opaque,
      hsluv: hsluvFromColor(opaque),
      oklch: OklchColor.fromColor(opaque),
      hctHue: hct.hue,
      hctChroma: hct.chroma,
      hctChromaPercent: _hctChromaShare(hct.hue, hct.chroma, hct.tone),
      hctTone: hct.tone,
      hsl: hslFromColor(opaque),
      hsv: hsvFromColor(opaque),
    );
  }

  factory fromHsluv(HSLuvColor hsluv) {
    final c = hsluvToColor(hsluv);
    final base = StudioColor.fromColor(c);
    return StudioColor(
      color: base.color,
      hsluv: hsluv,
      oklch: base.oklch,
      hctHue: base.hctHue,
      hctChroma: base.hctChroma,
      hctChromaPercent: base.hctChromaPercent,
      hctTone: base.hctTone,
      hsl: base.hsl,
      hsv: base.hsv,
    );
  }

  factory fromOklch(OklchColor oklch) {
    final c = oklch.toColor();
    final base = StudioColor.fromColor(c);
    return StudioColor(
      color: base.color,
      hsluv: base.hsluv,
      oklch: oklch,
      hctHue: base.hctHue,
      hctChroma: base.hctChroma,
      hctChromaPercent: base.hctChromaPercent,
      hctTone: base.hctTone,
      hsl: base.hsl,
      hsv: base.hsv,
    );
  }

  /// HCT color whose chroma is [chromaPercent] of what the hue and tone
  /// can reach, so every value from 0 to 100 gives a different color.
  factory fromHctRelative(double hue, double chromaPercent, double tone) {
    final normHue = ((hue % 360.0) + 360.0) % 360.0;
    final percent = chromaPercent.clamp(0.0, 100.0).toDouble();
    final clampedTone = tone.clamp(0.0, 100.0).toDouble();
    final chroma = _maxHctChroma(normHue, clampedTone) * (percent / 100.0);
    final base = StudioColor.fromColor(
      Color(Hct.from(normHue, chroma, clampedTone).toInt()),
    );
    return StudioColor(
      color: base.color,
      hsluv: base.hsluv,
      oklch: base.oklch,
      hctHue: normHue,
      hctChroma: chroma,
      hctChromaPercent: percent,
      hctTone: clampedTone,
      hsl: base.hsl,
      hsv: base.hsv,
    );
  }

  /// The color at [hue], [saturationPct] and [lightnessPct] in [mode].
  factory fromSpace(
    ColorSpaceMode mode, {
    required double hue,
    required double saturationPct,
    required double lightnessPct,
  }) {
    final h = ((hue % 360.0) + 360.0) % 360.0;
    final s = saturationPct.clamp(0.0, 100.0).toDouble();
    final l = lightnessPct.clamp(0.0, 100.0).toDouble();
    return switch (mode) {
      ColorSpaceMode.hsluv => StudioColor.fromHsluv(
        HSLuvColor.fromHSL(h, s, l),
      ),
      ColorSpaceMode.oklch => StudioColor.fromOklch(
        OklchColor.fromRelative(hue: h, saturationPercent: s, lightness: l),
      ),
      ColorSpaceMode.hct => StudioColor.fromHctRelative(h, s, l),
      ColorSpaceMode.hsl => StudioColor.fromHsl(
        HSLColor.fromAHSL(1.0, h, s / 100.0, l / 100.0),
      ),
      ColorSpaceMode.hsv => StudioColor.fromHsv(
        HSVColor.fromAHSV(1.0, h, s / 100.0, l / 100.0),
      ),
    };
  }

  /// Picks a color in [mode], then keeps this color's sibling-space
  /// coordinates wherever the picked representation cannot express them.
  StudioColor withSpaceSample(
    ColorSpaceMode mode, {
    required double hue,
    required double saturationPct,
    required double lightnessPct,
  }) {
    return StudioColor.fromSpace(
      mode,
      hue: hue,
      saturationPct: saturationPct,
      lightnessPct: lightnessPct,
    )._inheritUndefinedChannels(this, mode);
  }

  static double _maxHctChroma(double hue, double tone) =>
      Hct.from(hue, 150.0, tone).chroma;

  static double _hctChromaShare(double hue, double chroma, double tone) {
    final most = _maxHctChroma(hue, tone);
    if (most <= 1e-3) return 0.0;
    return ((chroma / most) * 100.0).clamp(0.0, 100.0).toDouble();
  }

  factory fromHsl(HSLColor hsl) {
    final c = hslToColor(hsl);
    final base = StudioColor.fromColor(c);
    return StudioColor(
      color: base.color,
      hsluv: base.hsluv,
      oklch: base.oklch,
      hctHue: base.hctHue,
      hctChroma: base.hctChroma,
      hctChromaPercent: base.hctChromaPercent,
      hctTone: base.hctTone,
      hsl: hsl,
      hsv: base.hsv,
    );
  }

  factory fromHsv(HSVColor hsv) {
    final c = hsvToColor(hsv);
    final base = StudioColor.fromColor(c);
    return StudioColor(
      color: base.color,
      hsluv: base.hsluv,
      oklch: base.oklch,
      hctHue: base.hctHue,
      hctChroma: base.hctChroma,
      hctChromaPercent: base.hctChromaPercent,
      hctTone: base.hctTone,
      hsl: base.hsl,
      hsv: hsv,
    );
  }

  /// Carries channel coordinates through representations where they have no
  /// visible meaning: hue at zero chroma, and hue plus chroma at black or
  /// white. Without this, editing lightness to either end of the range would
  /// erase the sibling spaces' coordinates.
  StudioColor _inheritUndefinedChannels(
    StudioColor previous,
    ColorSpaceMode editedSpace,
  ) {
    const epsilon = 1e-5;
    final maxChannel = math.max(color.r, math.max(color.g, color.b));
    final minChannel = math.min(color.r, math.min(color.g, color.b));
    final atEndpoint = maxChannel <= epsilon || minChannel >= 1.0 - epsilon;

    var nextHsluv = hsluv;
    var nextOklch = oklch;
    var nextHctHue = hctHue;
    var nextHctChroma = hctChroma;
    var nextHctChromaPercent = hctChromaPercent;
    var nextHctTone = hctTone;
    var nextHsl = hsl;
    var nextHsv = hsv;

    if (atEndpoint) {
      if (editedSpace != ColorSpaceMode.hsluv) {
        nextHsluv = HSLuvColor.fromHSL(
          previous.hsluv.hue,
          previous.hsluv.saturation,
          hsluv.lightness,
        );
      }
      if (editedSpace != ColorSpaceMode.oklch) {
        final inheritedHue = previous.oklch.hue;
        final inheritedPercent = previous.oklch.relativeSaturationPercent;
        nextOklch = OklchColor(
          lightness: oklch.lightness,
          chroma:
              OklchColor.maxChromaForLH(oklch.lightness, inheritedHue) *
              inheritedPercent /
              100.0,
          hue: inheritedHue,
          relativePercent: inheritedPercent,
        );
      }
      if (editedSpace != ColorSpaceMode.hct) {
        nextHctHue = previous.hctHue;
        nextHctChromaPercent = previous.hctChromaPercent;
        nextHctChroma =
            _maxHctChroma(nextHctHue, hctTone) * nextHctChromaPercent / 100.0;
      }
      if (editedSpace != ColorSpaceMode.hsl) {
        nextHsl = HSLColor.fromAHSL(
          1,
          previous.hsl.hue,
          previous.hsl.saturation,
          hsl.lightness,
        );
      }
      if (editedSpace != ColorSpaceMode.hsv) {
        nextHsv = HSVColor.fromAHSV(
          1,
          previous.hsv.hue,
          previous.hsv.saturation,
          hsv.value,
        );
      }
    } else {
      // CAM16 amplifies insignificant floating-point noise around the grey
      // axis into a chroma of one or two units. Treat truly achromatic RGB as
      // zero chroma everywhere while carrying only the now-undefined hue.
      final achromatic = maxChannel - minChannel <= 1e-9;
      if (editedSpace != ColorSpaceMode.hsluv &&
          (achromatic || hsluv.saturation <= 0.0001)) {
        nextHsluv = HSLuvColor.fromHSL(
          previous.hsluv.hue,
          achromatic ? 0.0 : hsluv.saturation,
          hsluv.lightness,
        );
      }
      if (editedSpace != ColorSpaceMode.oklch &&
          (achromatic || oklch.chroma <= epsilon)) {
        nextOklch = OklchColor(
          lightness: oklch.lightness,
          chroma: achromatic ? 0.0 : oklch.chroma,
          hue: previous.oklch.hue,
          relativePercent: achromatic ? 0.0 : oklch.relativePercent,
        );
      }
      if (editedSpace != ColorSpaceMode.hct &&
          (achromatic || hctChroma <= epsilon)) {
        nextHctHue = previous.hctHue;
        nextHctChroma = achromatic ? 0.0 : hctChroma;
        nextHctChromaPercent = achromatic ? 0.0 : hctChromaPercent;
      }
      if (editedSpace != ColorSpaceMode.hsl &&
          (achromatic || hsl.saturation <= epsilon)) {
        nextHsl = HSLColor.fromAHSL(
          1,
          previous.hsl.hue,
          achromatic ? 0.0 : hsl.saturation,
          hsl.lightness,
        );
      }
      if (editedSpace != ColorSpaceMode.hsv &&
          (achromatic || hsv.saturation <= epsilon)) {
        nextHsv = HSVColor.fromAHSV(
          1,
          previous.hsv.hue,
          achromatic ? 0.0 : hsv.saturation,
          hsv.value,
        );
      }
    }

    if (identical(nextHsluv, hsluv) &&
        identical(nextOklch, oklch) &&
        nextHctHue == hctHue &&
        nextHctChroma == hctChroma &&
        nextHctChromaPercent == hctChromaPercent &&
        nextHctTone == hctTone &&
        identical(nextHsl, hsl) &&
        identical(nextHsv, hsv)) {
      return this;
    }
    return StudioColor(
      color: color,
      hsluv: nextHsluv,
      oklch: nextOklch,
      hctHue: nextHctHue,
      hctChroma: nextHctChroma,
      hctChromaPercent: nextHctChromaPercent,
      hctTone: nextHctTone,
      hsl: nextHsl,
      hsv: nextHsv,
    );
  }

  /// Uppercase `#RRGGBB` hex string.
  String get hex => colorToHex(color);

  String get oklchDisplay => oklch.toCssString();

  /// Channels ordered uniformly as [Hue, Saturation/Chroma, Lightness/Tone/Value].
  List<ChannelDescriptor> channelsFor(ColorSpaceMode mode) {
    return switch (mode) {
      ColorSpaceMode.hsluv => [
        ChannelDescriptor(
          index: 0,
          name: 'Hue',
          shortName: 'H',
          value: hsluv.hue,
          min: 0,
          max: 360,
          unit: '°',
          formattedValue: '${hsluv.hue.round()}°',
        ),
        ChannelDescriptor(
          index: 1,
          name: 'Saturation',
          shortName: 'S',
          value: hsluv.saturation,
          min: 0,
          max: 100,
          unit: '%',
          formattedValue: '${hsluv.saturation.round()}%',
        ),
        ChannelDescriptor(
          index: 2,
          name: 'Lightness',
          shortName: 'L',
          value: hsluv.lightness,
          min: 0,
          max: 100,
          unit: '%',
          formattedValue: '${hsluv.lightness.round()}%',
        ),
      ],
      ColorSpaceMode.oklch => [
        ChannelDescriptor(
          index: 0,
          name: 'Hue',
          shortName: 'h',
          value: oklch.hue,
          min: 0,
          max: 360,
          unit: '°',
          formattedValue: '${oklch.hue.round()}°',
        ),
        ChannelDescriptor(
          index: 1,
          name: 'Chroma',
          shortName: 'C',
          value: oklch.relativeSaturationPercent,
          min: 0,
          max: 100,
          unit: '%',
          formattedValue: '${oklch.relativeSaturationPercent.round()}%',
          secondaryLabel: 'C ${oklch.chroma.toStringAsFixed(3)}',
        ),
        ChannelDescriptor(
          index: 2,
          name: 'Lightness',
          shortName: 'L',
          value: oklch.lightness,
          min: 0,
          max: 100,
          unit: '%',
          formattedValue: '${oklch.lightness.round()}%',
        ),
      ],
      ColorSpaceMode.hct => [
        ChannelDescriptor(
          index: 0,
          name: 'Hue',
          shortName: 'H',
          value: hctHue,
          min: 0,
          max: 360,
          unit: '°',
          formattedValue: '${hctHue.round()}°',
        ),
        ChannelDescriptor(
          index: 1,
          name: 'Chroma',
          shortName: 'C',
          value: hctChromaPercent,
          min: 0,
          max: 100,
          unit: '%',
          formattedValue: '${hctChromaPercent.round()}%',
          secondaryLabel: 'C ${hctChroma.round()}',
        ),
        ChannelDescriptor(
          index: 2,
          name: 'Tone',
          shortName: 'T',
          value: hctTone,
          min: 0,
          max: 100,
          unit: '',
          formattedValue: hctTone.round().toString(),
        ),
      ],
      ColorSpaceMode.hsl => [
        ChannelDescriptor(
          index: 0,
          name: 'Hue',
          shortName: 'H',
          value: hsl.hue,
          min: 0,
          max: 360,
          unit: '°',
          formattedValue: '${hsl.hue.round()}°',
        ),
        ChannelDescriptor(
          index: 1,
          name: 'Saturation',
          shortName: 'S',
          value: hsl.saturation * 100,
          min: 0,
          max: 100,
          unit: '%',
          formattedValue: '${(hsl.saturation * 100).round()}%',
        ),
        ChannelDescriptor(
          index: 2,
          name: 'Lightness',
          shortName: 'L',
          value: hsl.lightness * 100,
          min: 0,
          max: 100,
          unit: '%',
          formattedValue: '${(hsl.lightness * 100).round()}%',
        ),
      ],
      ColorSpaceMode.hsv => [
        ChannelDescriptor(
          index: 0,
          name: 'Hue',
          shortName: 'H',
          value: hsv.hue,
          min: 0,
          max: 360,
          unit: '°',
          formattedValue: '${hsv.hue.round()}°',
        ),
        ChannelDescriptor(
          index: 1,
          name: 'Saturation',
          shortName: 'S',
          value: hsv.saturation * 100,
          min: 0,
          max: 100,
          unit: '%',
          formattedValue: '${(hsv.saturation * 100).round()}%',
        ),
        ChannelDescriptor(
          index: 2,
          name: 'Value',
          shortName: 'V',
          value: hsv.value * 100,
          min: 0,
          max: 100,
          unit: '%',
          formattedValue: '${(hsv.value * 100).round()}%',
        ),
      ],
    };
  }

  /// Updates a single channel in [mode], returning a new [StudioColor].
  StudioColor withChannelValue(
    ColorSpaceMode mode,
    int channelIndex,
    double newValue,
  ) {
    final updated = switch (mode) {
      ColorSpaceMode.hsluv => switch (channelIndex) {
        0 => StudioColor.fromHsluv(
          hsluv.withHue(((newValue % 360.0) + 360.0) % 360.0),
        ),
        1 => StudioColor.fromHsluv(
          hsluv.withSaturation(newValue.clamp(0.0, 100.0)),
        ),
        _ => StudioColor.fromHsluv(
          hsluv.withLightness(newValue.clamp(0.0, 100.0)),
        ),
      },
      ColorSpaceMode.oklch => switch (channelIndex) {
        0 => StudioColor.fromOklch(
          OklchColor.fromRelative(
            hue: newValue,
            saturationPercent: oklch.relativeSaturationPercent,
            lightness: oklch.lightness,
          ),
        ),
        1 => StudioColor.fromOklch(
          OklchColor.fromRelative(
            hue: oklch.hue,
            saturationPercent: newValue,
            lightness: oklch.lightness,
          ),
        ),
        _ => StudioColor.fromOklch(
          OklchColor.fromRelative(
            hue: oklch.hue,
            saturationPercent: oklch.relativeSaturationPercent,
            lightness: newValue,
          ),
        ),
      },
      ColorSpaceMode.hct => switch (channelIndex) {
        0 => StudioColor.fromHctRelative(newValue, hctChromaPercent, hctTone),
        1 => StudioColor.fromHctRelative(hctHue, newValue, hctTone),
        _ => StudioColor.fromHctRelative(hctHue, hctChromaPercent, newValue),
      },
      ColorSpaceMode.hsl => switch (channelIndex) {
        0 => StudioColor.fromHsl(
          hsl.withHue(((newValue % 360.0) + 360.0) % 360.0),
        ),
        1 => StudioColor.fromHsl(
          hsl.withSaturation((newValue / 100.0).clamp(0.0, 1.0)),
        ),
        _ => StudioColor.fromHsl(
          hsl.withLightness((newValue / 100.0).clamp(0.0, 1.0)),
        ),
      },
      ColorSpaceMode.hsv => switch (channelIndex) {
        0 => StudioColor.fromHsv(
          hsv.withHue(((newValue % 360.0) + 360.0) % 360.0),
        ),
        1 => StudioColor.fromHsv(
          hsv.withSaturation((newValue / 100.0).clamp(0.0, 1.0)),
        ),
        _ => StudioColor.fromHsv(
          hsv.withValue((newValue / 100.0).clamp(0.0, 1.0)),
        ),
      },
    };
    return updated._inheritUndefinedChannels(this, mode);
  }

  /// Fast color evaluation for rendering swatches/gradients along [channelIndex]
  /// where [value] is in that channel's natural [min..max] range.
  Color sampleChannel(ColorSpaceMode mode, int channelIndex, double value) {
    return switch (mode) {
      ColorSpaceMode.hsluv => switch (channelIndex) {
        0 => hsluvToColor(
          HSLuvColor.fromHSL(
            ((value % 360.0) + 360.0) % 360.0,
            hsluv.saturation,
            hsluv.lightness,
          ),
        ),
        1 => hsluvToColor(
          HSLuvColor.fromHSL(
            hsluv.hue,
            value.clamp(0.0, 100.0),
            hsluv.lightness,
          ),
        ),
        _ => hsluvToColor(
          HSLuvColor.fromHSL(
            hsluv.hue,
            hsluv.saturation,
            value.clamp(0.0, 100.0),
          ),
        ),
      },
      ColorSpaceMode.oklch => switch (channelIndex) {
        0 => OklchColor.fromRelative(
          hue: value,
          saturationPercent: oklch.relativeSaturationPercent,
          lightness: oklch.lightness,
        ).toColor(),
        1 => OklchColor.fromRelative(
          hue: oklch.hue,
          saturationPercent: value,
          lightness: oklch.lightness,
        ).toColor(),
        _ => OklchColor.fromRelative(
          hue: oklch.hue,
          saturationPercent: oklch.relativeSaturationPercent,
          lightness: value,
        ).toColor(),
      },
      ColorSpaceMode.hct => switch (channelIndex) {
        0 => sampleAcrossSpace(
          mode,
          hue: value,
          saturationPct: hctChromaPercent,
          lightnessPct: hctTone,
        ),
        1 => sampleAcrossSpace(
          mode,
          hue: hctHue,
          saturationPct: value,
          lightnessPct: hctTone,
        ),
        _ => sampleAcrossSpace(
          mode,
          hue: hctHue,
          saturationPct: hctChromaPercent,
          lightnessPct: value,
        ),
      },
      ColorSpaceMode.hsl => switch (channelIndex) {
        0 => hslToColor(hsl.withHue(((value % 360.0) + 360.0) % 360.0)),
        1 => hslToColor(hsl.withSaturation((value / 100.0).clamp(0.0, 1.0))),
        _ => hslToColor(hsl.withLightness((value / 100.0).clamp(0.0, 1.0))),
      },
      ColorSpaceMode.hsv => switch (channelIndex) {
        0 => hsvToColor(hsv.withHue(((value % 360.0) + 360.0) % 360.0)),
        1 => hsvToColor(hsv.withSaturation((value / 100.0).clamp(0.0, 1.0))),
        _ => hsvToColor(hsv.withValue((value / 100.0).clamp(0.0, 1.0))),
      },
    };
  }

  /// Generates a 11-step design system tonal scale (`50`..`950`) in [mode].
  List<({int token, Color color, double lightness})> tonalRamp(
    ColorSpaceMode mode,
  ) {
    const tokens = [50, 100, 200, 300, 400, 500, 600, 700, 800, 900, 950];
    const stops = [
      96.0,
      90.0,
      82.0,
      72.0,
      62.0,
      52.0,
      43.0,
      34.0,
      25.0,
      17.0,
      10.0,
    ];

    return [
      for (int i = 0; i < tokens.length; i++)
        (
          token: tokens[i],
          color: switch (mode) {
            ColorSpaceMode.hsluv => hsluvToColor(
              HSLuvColor.fromHSL(hsluv.hue, hsluv.saturation, stops[i]),
            ),
            ColorSpaceMode.oklch => OklchColor.fromRelative(
              hue: oklch.hue,
              saturationPercent: oklch.relativeSaturationPercent,
              lightness: stops[i],
            ).toColor(),
            ColorSpaceMode.hct => sampleAcrossSpace(
              mode,
              hue: hctHue,
              saturationPct: hctChromaPercent,
              lightnessPct: stops[i],
            ),
            ColorSpaceMode.hsl => hslToColor(
              hsl.withLightness(stops[i] / 100.0),
            ),
            ColorSpaceMode.hsv => hsvToColor(hsv.withValue(stops[i] / 100.0)),
          },
          lightness: stops[i],
        ),
    ];
  }

  @override
  List<Object> get props => [
    color,
    hsluv,
    oklch,
    hctHue,
    hctChroma,
    hctChromaPercent,
    hctTone,
    hsl,
    hsv,
  ];
}

/// The largest chroma sRGB can show in [mode] at [hue] and [lightnessPct],
/// measured in that space's own units.
double maxChromaAcrossSpace(
  ColorSpaceMode mode, {
  required double hue,
  required double lightnessPct,
}) {
  final h = normalizeHue(hue);
  final l = lightnessPct.clamp(0.0, 100.0);
  return switch (mode) {
    ColorSpaceMode.hsluv || ColorSpaceMode.hsl || ColorSpaceMode.hsv => 1.0,
    ColorSpaceMode.oklch => OklchColor.maxChromaForLH(l, h),
    ColorSpaceMode.hct => Hct.from(h, 150.0, l).chroma,
  };
}

/// How far from the grey axis [mode] can go at [hue] and [lightnessPct],
/// from 0 to about 1.
///
/// Spaces that normalise saturation reach the same distance everywhere, so
/// their gamut is a cylinder. The others reach as far as sRGB lets them.
double chromaReach(
  ColorSpaceMode mode, {
  required double hue,
  required double lightnessPct,
  double? maxChroma,
}) {
  const mostOklchChroma = 0.3;
  const mostHctChroma = 100.0;
  final most =
      maxChroma ??
      maxChromaAcrossSpace(mode, hue: hue, lightnessPct: lightnessPct);
  return switch (mode) {
    ColorSpaceMode.hsluv || ColorSpaceMode.hsl || ColorSpaceMode.hsv => 1.0,
    ColorSpaceMode.oklch => most / mostOklchChroma,
    ColorSpaceMode.hct => most / mostHctChroma,
  };
}

/// Samples [hue] at [saturationPct] and [lightnessPct] across any space.
///
/// Pass [maxChroma] when sampling several shares of the same hue and lightness
/// so OKLCH and HCT do not solve their gamut boundary once per share.
Color sampleAcrossSpace(
  ColorSpaceMode mode, {
  required double hue,
  required double saturationPct,
  required double lightnessPct,
  double? maxChroma,
}) {
  final h = normalizeHue(hue);
  final s = saturationPct.clamp(0.0, 100.0);
  final l = lightnessPct.clamp(0.0, 100.0);
  return switch (mode) {
    ColorSpaceMode.hsluv => hsluvToColor(HSLuvColor.fromHSL(h, s, l)),
    ColorSpaceMode.oklch => () {
      final most = maxChroma ?? OklchColor.maxChromaForLH(l.toDouble(), h);
      return OklchColor(
        lightness: l.toDouble(),
        chroma: most * (s / 100.0),
        hue: h,
        relativePercent: s.toDouble(),
      ).toColor();
    }(),
    ColorSpaceMode.hct => () {
      final most = maxChroma ?? Hct.from(h, 150.0, l).chroma;
      return Color(Hct.from(h, most * (s / 100.0), l).toInt());
    }(),
    ColorSpaceMode.hsl => hslToColor(
      HSLColor.fromAHSL(1.0, h, s / 100.0, l / 100.0),
    ),
    ColorSpaceMode.hsv => hsvToColor(
      HSVColor.fromAHSV(1.0, h, s / 100.0, l / 100.0),
    ),
  };
}
