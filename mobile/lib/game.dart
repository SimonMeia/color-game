import 'dart:math';

enum Answer { correct, wrong }

enum GameMode { classic, sprint }

final class Level {
  const Level(this.size, this.lightnessDifference);

  final int size;
  final double lightnessDifference;
}

// Each row starts a new grid size. The last difficulty repeats on longer runs.
const _progression = [
  [0.165, 0.120, 0.090],
  [0.140, 0.100, 0.075],
  [0.120, 0.085, 0.065],
  [0.105, 0.078, 0.058],
  [0.095, 0.070, 0.053],
  [0.085, 0.064, 0.048],
  [0.078, 0.058, 0.044],
  [0.072, 0.052, 0.038],
];

Level levelForScore(int score) {
  final step = min(score, _progression.length * 3 - 1);
  return Level(3 + step ~/ 3, _progression[step ~/ 3][step % 3]);
}

final class Board {
  Board.square({
    required this.size,
    required this.target,
    required this.baseColor,
    required this.targetColor,
  }) : playableCells = List.unmodifiable(
         List.generate(size * size, (index) => index),
       );

  final int size;
  final List<int> playableCells;
  final int target;
  final int baseColor;
  final int targetColor;

  int colorAt(int index) => index == target ? targetColor : baseColor;
}

final class GameSession {
  GameSession(this._random, {this.mode = GameMode.classic}) {
    _board = generateBoard(levelForScore(0), _random);
  }

  final Random _random;
  final GameMode mode;
  late Board _board;
  int _score = 0;
  int _round = 1;
  int _correctAnswers = 0;
  Answer? _answer;
  int? _selection;

  Board get board => _board;
  int get score => _score;
  int get round => _round;
  bool get hasNextRound =>
      _answer == Answer.correct ||
      (_answer == Answer.wrong && mode == GameMode.sprint);
  Answer? get answer => _answer;
  int? get selection => _selection;

  Answer? select(int index) {
    if (_answer != null || !_board.playableCells.contains(index)) return null;
    _selection = index;
    if (index == _board.target) {
      _score++;
      _correctAnswers++;
      return _answer = Answer.correct;
    }
    if (mode == GameMode.sprint) _score--;
    return _answer = Answer.wrong;
  }

  void nextRound() {
    if (!hasNextRound) return;
    _round++;
    _board = generateBoard(levelForScore(_correctAnswers), _random);
    _answer = null;
    _selection = null;
  }
}

// The entries use OKLCH lightness, chroma and hue in degrees.
const _palette = [
  (0.56, 0.140, 23.0),
  (0.59, 0.130, 48.0),
  (0.65, 0.125, 90.0),
  (0.56, 0.130, 145.0),
  (0.55, 0.105, 186.0),
  (0.54, 0.108, 231.0),
  (0.55, 0.150, 278.0),
  (0.56, 0.142, 315.0),
];

Board generateBoard(Level level, Random random) {
  final (lightness, initialChroma, hue) =
      _palette[random.nextInt(_palette.length)];
  final targetLightness = random.nextBool()
      ? lightness + level.lightnessDifference
      : lightness - level.lightnessDifference;
  final angle = hue * pi / 180;

  // Reduce the same amount of chroma for both colors if either leaves sRGB.
  // This preserves the lightness difference and avoids clipping one color.
  var chroma = initialChroma;
  while (chroma > 0.001) {
    final a = chroma * cos(angle);
    final b = chroma * sin(angle);
    final base = _oklabToSrgb(lightness, a, b);
    final target = _oklabToSrgb(targetLightness, a, b);
    if (base != null && target != null && base != target) {
      return Board.square(
        size: level.size,
        target: random.nextInt(level.size * level.size),
        baseColor: base,
        targetColor: target,
      );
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
