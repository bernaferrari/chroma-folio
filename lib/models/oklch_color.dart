import 'package:material_ui/material_ui.dart';
import 'package:chroma_folio_core/oklch.dart';
export 'package:chroma_folio_core/oklch.dart';

OklchColor oklchFromColor(Color color) =>
    OklchColor.fromRgb(color.r, color.g, color.b);

extension FlutterOklch on OklchColor {
  Color toColor() {
    final (r, g, b) = toRgb();
    return Color.from(alpha: 1, red: r, green: g, blue: b);
  }
}
