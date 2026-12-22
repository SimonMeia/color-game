import 'dart:math';

// OKLCH lightness, chroma and hue in degrees.
typedef OklchColor = (double lightness, double chroma, double hue);

enum ColorPack {
  classic('classic', 'Classique', [
    (0.56, 0.140, 23.0),
    (0.59, 0.130, 48.0),
    (0.65, 0.125, 90.0),
    (0.56, 0.130, 145.0),
    (0.55, 0.105, 186.0),
    (0.54, 0.108, 231.0),
    (0.55, 0.150, 278.0),
    (0.56, 0.142, 315.0),
  ]),
  pastel('pastel', 'Pastel', [
    (0.74, 0.085, 12.0),
    (0.76, 0.080, 55.0),
    (0.76, 0.095, 99.0),
    (0.75, 0.078, 160.0),
    (0.74, 0.075, 224.0),
    (0.74, 0.090, 300.0),
  ]),
  neon('neon', 'Néon', [
    (0.64, 0.220, 22.0),
    (0.66, 0.210, 53.0),
    (0.66, 0.225, 128.0),
    (0.65, 0.200, 177.0),
    (0.62, 0.220, 251.0),
    (0.64, 0.235, 329.0),
  ]),
  ocean('ocean', 'Océan', [
    (0.58, 0.112, 164.0),
    (0.65, 0.120, 180.0),
    (0.70, 0.100, 198.0),
    (0.61, 0.112, 220.0),
    (0.51, 0.130, 242.0),
    (0.49, 0.145, 268.0),
  ]);

  const ColorPack(this.id, this.label, this.colors);

  final String id;
  final String label;
  final List<OklchColor> colors;

  static ColorPack fromId(String? id) =>
      values.firstWhere((pack) => pack.id == id, orElse: () => classic);
}

(int, int) paletteColorPair(OklchColor color, double lightnessOffset) {
  final (lightness, initialChroma, hue) = color;
  final targetLightness = lightness + lightnessOffset;
  final angle = hue * pi / 180;

  // Reduce the same amount of chroma for both colors if either leaves sRGB.
  // This preserves the lightness difference and avoids clipping one color.
  var chroma = initialChroma;
  while (chroma > 0.001) {
    final a = chroma * cos(angle);
    final b = chroma * sin(angle);
    final base = _oklabToSrgb(lightness, a, b);
    final target = _oklabToSrgb(targetLightness, a, b);
    if (base != null &&
        target != null &&
        (lightnessOffset == 0 || base != target)) {
      return (base, target);
    }
    chroma *= 0.85;
  }

  throw StateError(
    'Could not generate two distinct sRGB colors for this level.',
  );
}

int? _oklabToSrgb(double lightness, double a, double b) {
  final l = _cube(lightness + 0.3963377774 * a + 0.2158037573 * b);
  final m = _cube(lightness - 0.1055613458 * a - 0.0638541728 * b);
  final s = _cube(lightness - 0.0894841775 * a - 1.2914855480 * b);

  final red = 4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s;
  final green = -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s;
  final blue = -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s;
  if ([red, green, blue].any((channel) => channel < 0 || channel > 1)) {
    return null;
  }

  return 0xff000000 | _encode(red) << 16 | _encode(green) << 8 | _encode(blue);
}

double _cube(double value) => value * value * value;

int _encode(double channel) {
  final encoded = channel <= 0.0031308
      ? 12.92 * channel
      : 1.055 * pow(channel, 1 / 2.4) - 0.055;
  return (encoded * 255).round();
}
