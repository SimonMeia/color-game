import 'dart:math';

import 'package:flutter/material.dart';

import 'game.dart';

enum BoardPattern {
  rows('Par lignes'),
  diagonal('Vague diagonale'),
  spiral('Spirale'),
  corners('Coins opposés'),
  center('Depuis le centre');

  const BoardPattern(this.label);

  final String label;

  List<double> offsets(int columns, {int? rows}) {
    final height = rows ?? columns;
    if (this == spiral) {
      final order = <int>[];
      for (var layer = 0; layer * 2 < min(columns, height); layer++) {
        final right = columns - 1 - layer;
        final bottom = height - 1 - layer;
        for (var row = layer; row <= bottom; row++) {
          order.add(row * columns + right);
        }
        for (var col = right - 1; col >= layer; col--) {
          order.add(bottom * columns + col);
        }
        for (var row = bottom - 1; row >= layer && layer < right; row--) {
          order.add(row * columns + layer);
        }
        for (var col = layer + 1; col < right && layer < bottom; col++) {
          order.add(layer * columns + col);
        }
      }
      final offsets = List<double>.filled(columns * height, 0);
      for (var rank = 0; rank < order.length; rank++) {
        offsets[order[rank]] = rank / max(1, order.length - 1);
      }
      return offsets;
    }

    final ranks = List.generate(columns * height, (index) {
      final row = index ~/ columns;
      final col = index % columns;
      final bottom = height - 1;
      final right = columns - 1;
      return switch (this) {
        BoardPattern.rows => row,
        BoardPattern.diagonal => row + col,
        BoardPattern.corners =>
          -(row - col).abs() +
              min(min(row, bottom - row), min(col, right - col)),
        BoardPattern.center =>
          (2 * row - bottom).abs() + (2 * col - right).abs(),
        BoardPattern.spiral => throw StateError(
          'Spiral ranks are generated in ring order.',
        ),
      };
    });
    final first = ranks.reduce(min);
    final range = max(1, ranks.reduce(max) - first);
    return [for (final rank in ranks) (rank - first) / range];
  }
}

enum BoardMotionDirection {
  entrance,
  exit;

  static const duration = Duration(milliseconds: 280);

  List<double> offsetsFor(BoardPattern pattern, int columns, {int? rows}) {
    final offsets = pattern.offsets(columns, rows: rows);
    return this == entrance
        ? [for (final offset in offsets) 1 - offset]
        : offsets;
  }

  List<double> playfieldOffsets(
    BoardPattern pattern,
    Playfield board,
    BoardKind kind,
  ) => kind == BoardKind.mirror
      ? mirroredOffsetsFor(pattern, board.groups.first.columns, board.rows)
      : offsetsFor(pattern, board.columns, rows: board.rows);

  List<double> mirroredOffsetsFor(
    BoardPattern pattern,
    int halfColumns,
    int rows,
  ) {
    final half = offsetsFor(pattern, halfColumns, rows: rows);
    return [
      for (var row = 0; row < rows; row++) ...[
        for (var column = 0; column < halfColumns; column++)
          half[row * halfColumns + column],
        for (var column = halfColumns - 1; column >= 0; column--)
          half[row * halfColumns + column],
      ],
    ];
  }
}

const defaultBoardPattern = BoardPattern.corners;
const randomPatternName = 'random';

BoardPattern? decodeBoardPattern(String? name) => name == randomPatternName
    ? null
    : BoardPattern.values.asNameMap()[name] ?? defaultBoardPattern;

class BoardMotionTile extends StatelessWidget {
  const BoardMotionTile({
    super.key,
    required this.progress,
    required this.offset,
    required this.direction,
    required this.child,
  });

  final Animation<double> progress;
  final double offset;
  final BoardMotionDirection direction;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final enters = direction == BoardMotionDirection.entrance;
    const spread = 0.53;
    final start = offset * spread;

    return AnimatedBuilder(
      animation: progress,
      child: child,
      builder: (context, child) {
        final fraction = Interval(
          start,
          start + (1 - spread),
          curve: enters ? Curves.easeOutCubic : Curves.easeOutCubic.flipped,
        ).transform(progress.value);
        final visibility = enters ? fraction : 1 - fraction;
        return Opacity(
          opacity: visibility,
          child: Transform.scale(scale: 0.8 + visibility * 0.2, child: child),
        );
      },
    );
  }
}

// Each preview uses a real playfield. The hand and the tiles share one set of
// coordinates, including the larger gutters between mini-grids.
class PreviewBoard extends StatelessWidget {
  const PreviewBoard({
    super.key,
    required this.game,
    required this.milliseconds,
  });

  static const quadrantTaps = [1000, 2100, 3400, 4500];
  static const tapTime = 1600;
  static const roundTime = 2800;

  final GameSession game;
  final int milliseconds;

  static int tapIndex(GameSession game, int group) {
    final board = game.board.groups[group];
    // Demonstrate losing a life on the second Survival board.
    if (game.mode == GameMode.survival && game.round == 2) {
      return (board.target + 1) % board.playableCells.length;
    }
    return board.target;
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(painter: _PreviewPainter(game, milliseconds)),
  );
}

class _PreviewPainter extends CustomPainter {
  _PreviewPainter(this.game, this.time);

  final GameSession game;
  final int time;
  static const _ink = Color(0xff20231e);
  static const _boardSize = 264.0;
  static const _gap = 5.0;
  static const _gutter = 14.0;

  double _phase(int start, int duration) =>
      ((time - start) / duration).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    // Use a 320-unit square with space for the fingertip at the outer edges.
    canvas.scale(size.width / 320);
    canvas.translate(28, 24);
    final board = game.board;
    final side =
        (_boardSize -
            (board.groupColumns - 1) * _gutter -
            (board.columns - board.groupColumns) * _gap) /
        board.columns;
    final targets = <Offset>[];
    final four = game.config.board == BoardKind.twoByTwo;
    for (final (groupIndex, group) in board.groups.indexed) {
      final tap = four
          ? PreviewBoard.quadrantTaps[groupIndex]
          : PreviewBoard.tapTime;
      final hit = PreviewBoard.tapIndex(game, groupIndex);
      for (final index in group.playableCells) {
        final visual = board.visualIndex((group: groupIndex, index: index));
        final column = visual % board.columns;
        final row = visual ~/ board.columns;
        final center = Offset(
          column * (side + _gap) +
              (column ~/ group.columns) * (_gutter - _gap) +
              side / 2,
          row * (side + _gap) +
              (row ~/ group.rows) * (_gutter - _gap) +
              side / 2,
        );
        if (index == hit) targets.add(center);
        final entered = Curves.easeOutCubic.transform(
          _phase((column + row) * 22, 230),
        );
        final pressed = index == hit ? sin(pi * _phase(tap - 90, 215)) : 0;
        final width = side * entered * (1 - .1 * pressed);
        final rect = Rect.fromCenter(
          center: center,
          width: width,
          height: width,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, const Radius.circular(8)),
          Paint()..color = Color(group.colorAt(index)),
        );
        if (time >= tap && (index == group.target || index == hit)) {
          _mark(canvas, center, index == group.target, tap);
        }
      }
    }

    if (four) {
      _movingHand(canvas, targets);
    } else {
      for (final (i, target) in targets.indexed) {
        _singleTap(canvas, target, left: targets.length == 2 && i == 0);
      }
    }
  }

  void _mark(Canvas canvas, Offset center, bool correct, int tap) {
    final progress = Curves.easeOutBack.transform(_phase(tap, 230));
    if (progress == 0) return;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(progress);
    canvas.drawCircle(
      Offset.zero,
      14,
      Paint()..color = const Color(0xfffffef9),
    );
    final mark = correct
        ? (Path()
            ..moveTo(-7, 0)
            ..lineTo(-2, 5)
            ..lineTo(7, -5))
        : (Path()
            ..moveTo(-5, -5)
            ..lineTo(5, 5)
            ..moveTo(-5, 5)
            ..lineTo(5, -5));
    canvas.drawPath(
      mark,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = correct ? const Color(0xff466014) : const Color(0xffa74632),
    );
    canvas.restore();
  }

  void _movingHand(Canvas canvas, List<Offset> targets) {
    const taps = PreviewBoard.quadrantTaps;
    final arrival = Curves.easeOutCubic.transform(_phase(150, 720));
    final departure = Curves.easeIn.transform(_phase(taps.last + 220, 430));
    var position = Offset.lerp(
      targets.first + const Offset(45, 80),
      targets.first,
      arrival,
    )!;
    for (var i = 1; i < taps.length; i++) {
      final start = taps[i - 1] + 210;
      if (time < start) break;
      final progress = Curves.easeInOut.transform(
        _phase(start, taps[i] - start - 110),
      );
      position = Offset.lerp(targets[i - 1], targets[i], progress)!;
      position -= Offset(0, 23 * sin(pi * progress));
    }
    position += const Offset(32, 54) * departure;
    final tap = taps.lastWhere(
      (ms) => time >= ms - 100,
      orElse: () => taps.first,
    );
    _hand(canvas, position, tap, arrival * (1 - departure));
  }

  void _singleTap(Canvas canvas, Offset target, {required bool left}) {
    const tap = PreviewBoard.tapTime;
    final enter = Curves.easeOutCubic.transform(_phase(tap - 900, 760));
    final exit = Curves.easeIn.transform(_phase(tap + 270, 430));
    final offset = Offset(left ? -34 : 34, 65) * (1 - enter + exit);
    _hand(canvas, target + offset, tap, enter * (1 - exit), left: left);
  }

  void _hand(
    Canvas canvas,
    Offset tip,
    int tap,
    double opacity, {
    bool left = false,
  }) {
    if (opacity <= 0) return;
    canvas.save();
    canvas.translate(tip.dx, tip.dy);
    final ripple = _phase(tap, 360);
    if (ripple > 0 && ripple < 1) {
      canvas.drawCircle(
        Offset.zero,
        9 + 20 * Curves.easeOut.transform(ripple),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = Colors.white.withValues(alpha: 1 - ripple),
      );
    }
    final press = sin(pi * _phase(tap - 100, 240));
    final scale = .44 * (1 - .14 * press);
    canvas.scale(left ? -scale : scale, scale);
    canvas.rotate(-.27);
    final outline = Paint()
      ..color = _ink.withValues(alpha: opacity)
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 5;
    canvas.drawPath(
      _finger,
      Paint()..color = const Color(0xfffffdf6).withValues(alpha: opacity),
    );
    canvas.drawPath(_finger, outline);
    canvas.drawPath(_knuckles, outline);
    canvas.drawRRect(
      _cuff,
      Paint()..color = const Color(0xffe4eeac).withValues(alpha: opacity),
    );
    canvas.drawRRect(_cuff, outline);
    canvas.restore();
  }

  // The origin is the contact point, so pressing never shifts the fingertip.
  static final _finger = Path()
    ..moveTo(-13, 60)
    ..lineTo(-13, 0)
    ..cubicTo(-13, -19, 13, -19, 13, 0)
    ..lineTo(13, 34)
    ..cubicTo(16, 21, 36, 24, 36, 37)
    ..cubicTo(40, 27, 58, 31, 58, 44)
    ..cubicTo(64, 36, 80, 41, 80, 54)
    ..cubicTo(81, 93, 75, 99, 66, 118)
    ..lineTo(1, 118)
    ..cubicTo(-1, 105, -20, 94, -38, 68)
    ..cubicTo(-48, 51, -34, 42, -23, 50)
    ..close();

  static final _knuckles = Path()
    ..moveTo(13, 34)
    ..lineTo(13, 47)
    ..moveTo(36, 37)
    ..lineTo(36, 50)
    ..moveTo(58, 44)
    ..lineTo(58, 57);

  static final _cuff = RRect.fromRectAndRadius(
    const Rect.fromLTWH(-6, 109, 78, 29),
    const Radius.circular(10),
  );

  @override
  bool shouldRepaint(_PreviewPainter oldDelegate) =>
      oldDelegate.time != time || oldDelegate.game != game;
}
