import 'package:flutter/widgets.dart';

/// Studio colors, in light and dark versions.
class Pal {
  final Color bg, ink, soft, surf, panel, line, cloud;
  const Pal(this.bg, this.ink, this.soft, this.surf, this.panel, this.line, this.cloud);
  static const light = Pal(Color(0xFFFFC93C), Color(0xFF2A1442), Color(0xFF5B3F6E), Color(0xFFFFFAF2),
      Color(0xFFFFF6E6), Color(0xFF2A1442), Color(0x8CFFFFFF));
  static const dark = Pal(Color(0xFF1C0F33), Color(0xFFFFF1E0), Color(0xFFCDB9E4), Color(0xFF2C1A4D),
      Color(0xFF26163F), Color(0xFFFFC93C), Color(0x0FFFF1E0));
  static Pal of(BuildContext c) => MediaQuery.platformBrightnessOf(c) == Brightness.dark ? dark : light;
}

const accent = Color(0xFFFF3D7F);
const plum = Color(0xFF2A1442);

TextStyle fredoka(double size, Color color, {double weight = 600, double height = 1.15}) => TextStyle(
      fontFamily: 'Fredoka',
      fontSize: size,
      color: color,
      height: height,
      fontVariations: [FontVariation('wght', weight)],
    );

TextStyle nunito(double size, Color color, {double weight = 700, double height = 1.4}) => TextStyle(
      fontFamily: 'Nunito',
      fontSize: size,
      color: color,
      height: height,
      fontVariations: [FontVariation('wght', weight)],
    );
