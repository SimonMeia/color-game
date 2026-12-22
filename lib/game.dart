import 'dart:math';

import 'color_packs.dart';
import 'sprint.dart';

enum Answer { correct, wrong }

enum TileResult { groupSolved, levelSolved, wrong }

enum GameMode {
  classic('Classique'),
  sprint('Time Attack'),
  survival('Survival');

  const GameMode(this.label);

  final String label;
}

enum BoardKind {
  normal('Normal'),
  twoByTwo('2×2'),
  mirror('Mirror');

  const BoardKind(this.label);

  final String label;
}

typedef GameConfig = ({GameMode mode, BoardKind board});
typedef CellAddress = ({int group, int index});
typedef CellPair = (CellAddress, CellAddress);

const defaultGameConfig = (mode: GameMode.sprint, board: BoardKind.normal);
const playableModes = [GameMode.survival, GameMode.sprint];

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
  Board({
    required this.columns,
    required this.rows,
    required this.target,
    required this.baseColor,
    required this.targetColor,
  }) : playableCells = List.unmodifiable(
         List.generate(columns * rows, (index) => index),
       );

  final int columns;
  final int rows;
  final List<int> playableCells;
  final int target;
  final int baseColor;
  final int targetColor;

  int colorAt(int index) => index == target ? targetColor : baseColor;

  Answer? resolve(int index) {
    if (!playableCells.contains(index)) return null;
    return index == target ? Answer.correct : Answer.wrong;
  }
}

final class Playfield {
  Playfield._(List<Board> groups, {required this.groupColumns})
    : groups = List.unmodifiable(groups);

  final List<Board> groups;
  final int groupColumns;
  final Set<int> _solved = {};

  int get groupRows => groups.length ~/ groupColumns;
  int get columns => groups.first.columns * groupColumns;
  int get rows => groups.first.rows * groupRows;
  int get solvedCount => _solved.length;
  bool isSolved(int group) => _solved.contains(group);

  int visualIndex(CellAddress cell) {
    final group = groups[cell.group];
    final row =
        (cell.group ~/ groupColumns) * group.rows + cell.index ~/ group.columns;
    final column =
        (cell.group % groupColumns) * group.columns +
        cell.index % group.columns;
    return row * columns + column;
  }

  Answer? _answerAt(CellAddress cell) =>
      cell.group >= 0 && cell.group < groups.length
      ? groups[cell.group].resolve(cell.index)
      : null;

  TileResult? _select(CellAddress cell) {
    if (isSolved(cell.group)) return null;
    switch (_answerAt(cell)) {
      case null:
        return null;
      case Answer.wrong:
        return TileResult.wrong;
      case Answer.correct:
        _solved.add(cell.group);
        return solvedCount == groups.length
            ? TileResult.levelSolved
            : TileResult.groupSolved;
    }
  }
}

final class GameSession {
  static const startingLives = 3;

  GameSession(
    this._random, {
    this.config = (mode: GameMode.classic, board: BoardKind.normal),
    this.colorPack = ColorPack.classic,
  }) {
    _board = _generateBoard();
    _clock = mode == GameMode.survival ? _survivalClock() : SprintClock();
  }

  final Random _random;
  final GameConfig config;
  final ColorPack colorPack;
  late Playfield _board;
  late Countdown _clock;
  int _score = 0;
  int _round = 1;
  int _lives = startingLives;
  Answer? _answer;
  CellAddress? _selection;
  CellPair? _pairSelection;

  GameMode get mode => config.mode;
  Playfield get board => _board;
  int get score => _score;
  int get round => _round;
  int get lives => _lives;
  Duration get remaining => _clock.remaining;
  Duration get timeLimit => _clock.limit;
  bool get finished => switch (mode) {
    GameMode.classic => _answer == Answer.wrong,
    GameMode.sprint => _clock.expired,
    GameMode.survival => _lives == 0,
  };
  Answer? get answer => _answer;
  CellAddress? get selection => _selection;
  CellPair? get pairSelection => _pairSelection;

  Answer? elapse(Duration elapsed) {
    if (finished || mode == GameMode.classic) return null;
    if (mode == GameMode.survival && _answer != null) return null;
    _clock.elapse(elapsed);
    if (mode == GameMode.survival && _clock.expired) {
      return _recordAnswer(Answer.wrong);
    }
    return null;
  }

  TileResult? select(int index, {int group = 0}) {
    if (finished || _answer != null || config.board == BoardKind.mirror) {
      return null;
    }
    final cell = (group: group, index: index);
    final result = _board._select(cell);
    switch (result) {
      case TileResult.levelSolved:
        _selection = cell;
        _recordAnswer(Answer.correct);
      case TileResult.wrong:
        _selection = cell;
        _recordAnswer(Answer.wrong);
      case TileResult.groupSolved || null:
        break;
    }
    return result;
  }

  Answer? selectPair(CellPair pair) {
    if (finished || _answer != null || config.board != BoardKind.mirror) {
      return null;
    }
    final (first, second) = pair;
    if (first.group == second.group) return null;
    final firstAnswer = _board._answerAt(first);
    final secondAnswer = _board._answerAt(second);
    if (firstAnswer == null || secondAnswer == null) return null;
    _pairSelection = pair;
    return _recordAnswer(
      firstAnswer == Answer.correct && secondAnswer == Answer.correct
          ? Answer.correct
          : Answer.wrong,
    );
  }

  Answer _recordAnswer(Answer answer) {
    if (answer == Answer.correct) {
      _score++;
      final clock = _clock;
      if (mode == GameMode.sprint && clock is SprintClock) clock.reward();
    } else if (mode == GameMode.survival) {
      _lives--;
    }
    return _answer = answer;
  }

  void nextRound() {
    if (finished || _answer == null) return;
    if (mode != GameMode.survival || _answer == Answer.correct) _round++;
    _board = _generateBoard();
    _answer = null;
    _selection = null;
    _pairSelection = null;
    if (mode == GameMode.survival) _clock = _survivalClock();
  }

  SurvivalClock _survivalClock() => switch (config.board) {
    BoardKind.normal => SurvivalClock(_score),
    BoardKind.twoByTwo => SurvivalClock(
      _score,
      initialTime: const Duration(seconds: 8),
      minimumTime: const Duration(seconds: 3),
    ),
    BoardKind.mirror => SurvivalClock(
      _score,
      initialTime: const Duration(seconds: 7),
      minimumTime: const Duration(seconds: 3),
    ),
  };

  Playfield _generateBoard() => switch (config.board) {
    BoardKind.normal => Playfield._([
      generateBoard(levelForScore(_score), _random, pack: colorPack),
    ], groupColumns: 1),
    BoardKind.twoByTwo => _generateTwoByTwo(_score, _random, colorPack),
    BoardKind.mirror => _generateMirror(_score, _random, colorPack),
  };
}

Board generateBoard(
  Level level,
  Random random, {
  ColorPack pack = ColorPack.classic,
}) => _generateBoardWithColor(
  level,
  random,
  pack.colors[random.nextInt(pack.colors.length)],
);

Playfield _generateTwoByTwo(int score, Random random, ColorPack pack) {
  final level = Level(
    min(4, 2 + score ~/ 3),
    levelForScore(score).lightnessDifference,
  );
  final colors = pack.colors.toList();
  return Playfield._([
    for (var group = 0; group < 4; group++)
      _generateBoardWithColor(
        level,
        random,
        colors.removeAt(random.nextInt(colors.length)),
      ),
  ], groupColumns: 2);
}

Playfield _generateMirror(int score, Random random, ColorPack pack) {
  final columns = min(4, 2 + score ~/ 3);
  final rows = columns + 2;
  final (base, target) = _generateColorPair(
    levelForScore(score).lightnessDifference,
    random,
    pack.colors[random.nextInt(pack.colors.length)],
  );
  return Playfield._([
    for (var group = 0; group < 2; group++)
      Board(
        columns: columns,
        rows: rows,
        target: random.nextInt(columns * rows),
        baseColor: base,
        targetColor: target,
      ),
  ], groupColumns: 2);
}

Board _generateBoardWithColor(Level level, Random random, OklchColor color) {
  final (base, target) = _generateColorPair(
    level.lightnessDifference,
    random,
    color,
  );
  return Board(
    columns: level.size,
    rows: level.size,
    target: random.nextInt(level.size * level.size),
    baseColor: base,
    targetColor: target,
  );
}

(int, int) _generateColorPair(
  double lightnessDifference,
  Random random,
  OklchColor color,
) => paletteColorPair(
  color,
  random.nextBool() ? lightnessDifference : -lightnessDifference,
);
