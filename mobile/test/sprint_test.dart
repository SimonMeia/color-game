import 'dart:math';

import 'package:color_game/game.dart';
import 'package:color_game/sprint.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reserve is capped and bonuses never extend the global clock', () {
    final clock = SprintClock();
    clock.elapse(const Duration(milliseconds: 250), playable: true);
    clock.reward();
    expect(clock.time.reserve, const Duration(seconds: 5));
    expect(clock.time.remaining, const Duration(milliseconds: 29750));

    clock.elapse(const Duration(seconds: 2), playable: true);
    clock.reward();
    expect(clock.time.reserve, const Duration(seconds: 4));
    expect(clock.time.remaining, const Duration(milliseconds: 27750));
    clock.elapse(const Duration(milliseconds: 750), playable: false);
    expect(clock.time.reserve, const Duration(seconds: 4));
    expect(clock.time.remaining, const Duration(seconds: 27));
  });

  test(
    'an unanswered board expires the reserve before the global deadline',
    () {
      final clock = SprintClock();
      expect(
        clock.elapse(const Duration(seconds: 9), playable: true),
        SprintEnd.reserve,
      );
      expect(clock.time.reserve, Duration.zero);
      expect(clock.time.remaining, const Duration(seconds: 25));
    },
  );

  test('perfect fast answers still end at exactly 30 seconds', () {
    final clock = SprintClock();
    for (var second = 1; second < 30; second++) {
      expect(clock.elapse(const Duration(seconds: 1), playable: true), isNull);
      clock.reward();
    }
    expect(
      clock.elapse(const Duration(seconds: 2), playable: true),
      SprintEnd.time,
    );
    expect(clock.time.remaining, Duration.zero);
    expect(clock.time.reserve, const Duration(seconds: 4));
  });

  test(
    'a miss costs one point, advances the board and leaves difficulty intact',
    () {
      final game = GameSession(Random(42), mode: GameMode.sprint);
      for (var index = 0; index < 3; index++) {
        expect(game.select(game.board.target), Answer.correct);
        game.nextRound();
      }
      expect(game.board.size, 4);
      final miss = (game.board.target + 1) % game.board.playableCells.length;
      expect(game.select(miss), Answer.wrong);
      expect(game.select(game.board.target), isNull);
      expect(game.score, 2);
      expect(game.round, 4);
      game.nextRound();
      expect(game.round, 5);
      expect(game.board.size, 4);
    },
  );
}
