import 'dart:math';

import 'package:flutter/material.dart';

enum BoardPattern {
  rows('Par lignes'),
  diagonal('Vague diagonale'),
  spiral('Spirale'),
  corners('Coins opposés'),
  center('Depuis le centre');

  const BoardPattern(this.label);

  final String label;

  List<double> offsets(int size) {
    if (this == spiral) {
      final order = <int>[];
      for (var layer = 0; layer * 2 < size; layer++) {
        final end = size - 1 - layer;
        for (var row = layer; row <= end; row++) {
          order.add(row * size + end);
        }
        for (var col = end - 1; col >= layer; col--) {
          order.add(end * size + col);
        }
        for (var row = end - 1; row >= layer && layer < end; row--) {
          order.add(row * size + layer);
        }
        for (var col = layer + 1; col < end; col++) {
          order.add(layer * size + col);
        }
      }
      final offsets = List<double>.filled(size * size, 0);
      for (var rank = 0; rank < order.length; rank++) {
        offsets[order[rank]] = rank / max(1, order.length - 1);
      }
      return offsets;
    }

    final ranks = List.generate(size * size, (index) {
      final row = index ~/ size;
      final col = index % size;
      final end = size - 1;
      return switch (this) {
        rows => row,
        diagonal => row + col,
        corners =>
          end -
              (row - col).abs() +
              min(min(row, end - row), min(col, end - col)),
        center => (2 * row - end).abs() + (2 * col - end).abs(),
        spiral => throw StateError('Spiral ranks are generated in ring order.'),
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

  List<double> offsetsFor(BoardPattern pattern, int size) {
    final offsets = pattern.offsets(size);
    return this == entrance
        ? [for (final offset in offsets) 1 - offset]
        : offsets;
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
