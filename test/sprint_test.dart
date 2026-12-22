import 'dart:math';

import 'package:color_game/game.dart';
import 'package:color_game/sprint.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Sprint starts at ten seconds and a hit adds exactly one second', () {
    final clock = SprintClock();
    expect(clock.remaining, const Duration(seconds: 10));

    clock.elapse(const Duration(milliseconds: 250));
    clock.reward();
    expect(clock.remaining, const Duration(milliseconds: 10750));

    clock.elapse(const Duration(seconds: 2));
    clock.reward();
    expect(clock.remaining, const Duration(milliseconds: 9750));
    expect(clock.expired, isFalse);
  });

  test('the countdown stops at zero and a late reward cannot revive it', () {
    final clock = SprintClock();
    clock.elapse(const Duration(seconds: 12));
    expect(clock.remaining, Duration.zero);
    expect(clock.expired, isTrue);
    clock.reward();
    expect(clock.remaining, Duration.zero);
  });

  test('a miss advances the board with the same score and difficulty', () {
    final game = GameSession(Random(42), config: defaultGameConfig);
    for (var index = 0; index < 3; index++) {
      expect(
        game.select(game.board.groups.single.target),
        TileResult.levelSolved,
      );
      game.nextRound();
    }
    expect(game.board.columns, 4);
    final miss =
        (game.board.groups.single.target + 1) %
        game.board.groups.single.playableCells.length;
    expect(game.select(miss), TileResult.wrong);
    expect(game.select(game.board.groups.single.target), isNull);
    expect(game.score, 3);
    expect(game.round, 4);
    game.nextRound();
    expect(game.round, 5);
    expect(game.board.columns, 4);
  });
}
