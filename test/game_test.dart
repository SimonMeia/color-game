import 'dart:math';

import 'package:color_game/game.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('all classic levels produce one distinct and playable target', () {
    final random = Random(42);
    for (var score = 0; score <= 24; score++) {
      final level = levelForScore(score);
      expect(level.size, min(10, 3 + score ~/ 3));
      for (var sample = 0; sample < 50; sample++) {
        final board = generateBoard(level, random);
        expect(board.playableCells, hasLength(level.size * level.size));
        expect(board.playableCells, contains(board.target));
        expect(board.baseColor, isNot(board.targetColor));
        expect(board.baseColor >> 24, 255);
        expect(board.targetColor >> 24, 255);
        expect(
          board.playableCells.where(
            (index) => board.colorAt(index) != board.baseColor,
          ),
          [board.target],
        );
      }
    }
  });

  test(
    'classic progresses, ignores repeat taps and stops at the first miss',
    () {
      final game = GameSession(Random(42));
      expect(game.select(-1), isNull);
      for (var score = 1; score <= 25; score++) {
        expect(
          game.select(game.board.groups.single.target),
          TileResult.levelSolved,
        );
        expect(game.select(game.board.groups.single.target), isNull);
        expect(game.score, score);
        expect(game.round, score);
        game.nextRound();
        expect(game.round, score + 1);
      }
      expect(game.board.columns, 10);
      final wrong =
          (game.board.groups.single.target + 1) %
          game.board.groups.single.playableCells.length;
      expect(game.select(wrong), TileResult.wrong);
      game.nextRound();
      expect(game.select(game.board.groups.single.target), isNull);
      expect(game.score, 25);
    },
  );
}
