import 'dart:math';

import 'package:color_game/answer_feedback.dart';
import 'package:color_game/board_motion.dart';
import 'package:color_game/game.dart';
import 'package:color_game/main.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'all 100 tiles fit and the last one can be tapped on a small phone',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final expected = GameSession(Random(71));
      await tester.pumpWidget(
        ColorGameApp(
          initialRecord: 0,
          saveRecord: (_) async {},
          now: () => Duration.zero,
          random: Random(71),
        ),
      );
      await tester.tap(find.text('Jouer'));
      await tester.pumpAndSettle();

      for (var score = 0; score < 21; score++) {
        await tester.tap(find.byKey(ValueKey('tile-${expected.board.target}')));
        expected.select(expected.board.target);
        expected.nextRound();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();
      }

      final bottomRight = find.byKey(const ValueKey('tile-99'));
      expect(bottomRight.hitTestable(), findsOneWidget);
      await tester.tap(bottomRight);
      await tester.pump();
      expect(
        find.text(expected.board.target == 99 ? 'Bien vu !' : 'Raté !'),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Accueil'));
      await tester.pumpAndSettle();
    },
  );

  testWidgets('picker applies one pattern and reverses the entrance order', (
    tester,
  ) async {
    final choices = <BoardPattern?>[];
    final expected = GameSession(Random(19));
    await tester.pumpWidget(
      ColorGameApp(
        initialRecord: 0,
        saveRecord: (_) async {},
        now: () => Duration.zero,
        saveMotion: (choice) async => choices.add(choice),
        random: Random(19),
      ),
    );

    await tester.tap(find.text('Animations'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Coins opposés'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Spirale').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rejouer l’aperçu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Appliquer'));
    await tester.pumpAndSettle();
    expect(choices, [BoardPattern.spiral]);

    await tester.tap(find.text('Jouer'));
    await tester.pump();
    final tiles = find.byType(BoardMotionTile);
    final entrance = tester.widgetList<BoardMotionTile>(tiles).toList();
    expect(entrance, hasLength(9));
    expect(entrance[2].offset, 1);
    expect(entrance[4].offset, 0);
    final target = find.byKey(ValueKey('tile-${expected.board.target}'));
    await tester.tapAt(tester.getCenter(target));
    await tester.pump();
    expect(tester.widget<Text>(find.byKey(const ValueKey('score'))).data, '0');

    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));
    final exit = tester.widgetList<BoardMotionTile>(tiles).toList();
    expect(exit.first.direction, BoardMotionDirection.exit);
    expect(exit[2].offset, 0);
    expect(exit[4].offset, 1);
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const ValueKey('score'))).data, '1');
    await tester.tap(find.byTooltip('Accueil'));
    await tester.pumpAndSettle();
  });

  testWidgets('random reuses the exit pattern even when the next grid grows', (
    tester,
  ) async {
    final expected = GameSession(Random(19));
    await tester.pumpWidget(
      ColorGameApp(
        initialRecord: 0,
        saveRecord: (_) async {},
        initialMotion: null,
        now: () => Duration.zero,
        random: Random(19),
      ),
    );
    await tester.tap(find.text('Jouer'));
    await tester.pumpAndSettle();
    final tiles = find.byType(BoardMotionTile);
    for (var score = 0; score < 4; score++) {
      await tester.tap(find.byKey(ValueKey('tile-${expected.board.target}')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 240));
      final exit = tester.widgetList<BoardMotionTile>(tiles).toList();
      final offsets = exit.map((tile) => tile.offset).toList();
      final pattern = BoardPattern.values.singleWhere(
        (pattern) => listEquals(pattern.offsets(expected.board.size), offsets),
      );

      expected.select(expected.board.target);
      expected.nextRound();
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(
        BoardMotionDirection.duration + const Duration(milliseconds: 16),
      );
      await tester.pump();
      final entrance = tester.widgetList<BoardMotionTile>(tiles).toList();
      expect(entrance.first.direction, BoardMotionDirection.entrance);
      expect(
        entrance.map((tile) => tile.offset),
        BoardMotionDirection.entrance.offsetsFor(pattern, expected.board.size),
      );
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byTooltip('Accueil'));
    await tester.pumpAndSettle();
  });

  testWidgets('reduced motion skips board transitions', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      ColorGameApp(
        initialRecord: 0,
        saveRecord: (_) async {},
        now: () => Duration.zero,
      ),
    );
    await tester.tap(find.text('Jouer'));
    await tester.pump();
    expect(find.byType(BoardMotionTile), findsNothing);
    expect(find.byKey(const ValueKey('tile-8')), findsOneWidget);
    await tester.tap(find.byTooltip('Accueil'));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'Play opens the timed game, highlights answers and saves the final score',
    (tester) async {
      var now = Duration.zero;
      final saves = <int>[];
      const channel = MethodChannel('dev.meia.color_game/haptics');
      final haptics = <bool>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        expect(call.method, 'answer');
        haptics.add(call.arguments as bool);
        return null;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      final expected = GameSession(Random(4), mode: GameMode.sprint);
      await tester.pumpWidget(
        ColorGameApp(
          initialRecord: 0,
          saveRecord: (score) async => saves.add(score),
          now: () => now,
          random: Random(4),
        ),
      );
      expect(find.textContaining('Sprint'), findsNothing);
      await tester.tap(find.text('Jouer'));
      await tester.pumpAndSettle();
      expect(find.text('10,0 s'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.text('Record 0'), findsOneWidget);

      final answers = [Answer.correct, Answer.correct, Answer.wrong];
      final displayedTimes = ['10,3 s', '10,5 s', '9,8 s'];
      for (final (round, answer) in answers.indexed) {
        now += const Duration(milliseconds: 750);
        final board = expected.board;
        final index = answer == Answer.correct
            ? board.target
            : (board.target + 1) % board.playableCells.length;
        await tester.tap(find.byKey(ValueKey('tile-$index')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(
          find.text(answer == Answer.correct ? 'Bien vu !' : 'Raté !'),
          findsOneWidget,
        );
        expect(
          find.text('+1 s'),
          answer == Answer.correct ? findsOneWidget : findsNothing,
        );
        final selected = find.byKey(ValueKey('tile-$index'));
        expect(
          find.descendant(
            of: selected,
            matching: find.byIcon(
              answer == Answer.correct
                  ? Icons.check_rounded
                  : Icons.close_rounded,
            ),
          ),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.check_rounded), findsOneWidget);
        expect(
          find.byIcon(Icons.close_rounded),
          answer == Answer.wrong ? findsOneWidget : findsNothing,
        );
        expect(haptics, [
          for (final outcome in answers.take(round + 1))
            outcome == Answer.correct,
        ]);
        expect(saves, isEmpty);
        expect(find.text(displayedTimes[round]), findsOneWidget);
        expected.select(index);
        expected.nextRound();
        await tester.pump(const Duration(milliseconds: 330));
        await tester.pumpAndSettle();
      }
      final score = tester.widget<Text>(find.byKey(const ValueKey('score')));
      expect(score.data, '2');
      expect(score.style!.fontSize, greaterThanOrEqualTo(40));
      now += const Duration(seconds: 10);
      await tester.pump(const Duration(milliseconds: 60));
      expect(find.text('Points · Temps écoulé'), findsOneWidget);
      expect(saves, [2]);

      await tester.tap(find.text('Rejouer'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('score'))).data,
        '0',
      );
      expect(find.text('Record 2'), findsOneWidget);
      expect(find.text('10,0 s'), findsOneWidget);
      await tester.tap(find.byTooltip('Accueil'));
      await tester.pumpAndSettle();
      expect(find.text('Record 2'), findsOneWidget);
    },
  );

  testWidgets(
    'feedback holds, then the next answer pushes it out of the slot',
    (tester) async {
      final expected = GameSession(Random(52), mode: GameMode.sprint);
      await tester.pumpWidget(
        ColorGameApp(
          initialRecord: 0,
          saveRecord: (_) async {},
          now: () => Duration.zero,
          random: Random(52),
        ),
      );
      await tester.tap(find.text('Jouer'));
      await tester.pumpAndSettle();
      expect(find.text('Touche la case qui change de nuance.'), findsNothing);
      expect(find.text('Manche 1'), findsNothing);
      expect(find.text('3 × 3'), findsNothing);

      Future<void> answer(bool correct) async {
        final board = expected.board;
        final index = correct
            ? board.target
            : (board.target + 1) % board.playableCells.length;
        await tester.tap(find.byKey(ValueKey('tile-$index')));
        await tester.pump();
        expected.select(index);
        expected.nextRound();
      }

      Future<void> advanceBoard() async {
        await tester.pump(const Duration(milliseconds: 320));
        await tester.pumpAndSettle(const Duration(milliseconds: 16));
        expect(find.byType(BoardMotionTile), findsNothing);
      }

      final fade = find.descendant(
        of: find.byType(AnswerFeedback),
        matching: find.byType(Opacity),
      );
      await answer(true);
      await advanceBoard();
      expect(find.text('Bien vu !'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 450));
      expect(tester.widget<Opacity>(fade).opacity, 1);
      await tester.pump(const Duration(milliseconds: 75));
      await tester.pump(const Duration(milliseconds: 65));
      expect(tester.widget<Opacity>(fade).opacity, inExclusiveRange(0, 1));
      await tester.pumpAndSettle();
      expect(find.text('Bien vu !'), findsNothing);

      await answer(false);
      await advanceBoard();
      final older = find.text('Raté !');
      final newer = find.text('Bien vu !');
      final restingY = tester.getCenter(older).dy;
      await answer(true);
      expect(older, findsOneWidget);
      expect(newer, findsOneWidget);
      expect(tester.getCenter(newer).dy, greaterThan(restingY));

      await tester.pump(const Duration(milliseconds: 95));
      expect(tester.getCenter(older).dy, lessThan(restingY));
      expect(tester.getCenter(newer).dy, greaterThan(restingY));

      await tester.pump(const Duration(milliseconds: 120));
      expect(older, findsNothing);
      expect(tester.getCenter(newer).dy, closeTo(restingY, 2));

      await tester.pump(const Duration(milliseconds: 335));
      expect(find.text('Bien vu !'), findsOneWidget);

      await tester.tap(find.byTooltip('Accueil'));
      await tester.pumpAndSettle();
      expect(find.byType(AnswerFeedback), findsNothing);
    },
  );

  testWidgets('the timed game pauses in the background and rejects late taps', (
    tester,
  ) async {
    var now = Duration.zero;
    final expected = GameSession(Random(4), mode: GameMode.sprint);
    await tester.pumpWidget(
      ColorGameApp(
        initialRecord: 0,
        saveRecord: (_) async {},
        now: () => now,
        random: Random(4),
      ),
    );
    expect(find.textContaining('Sprint'), findsNothing);
    await tester.tap(find.text('Jouer'));
    await tester.pumpAndSettle();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    now += const Duration(seconds: 40);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.text('10,0 s'), findsOneWidget);

    now += const Duration(seconds: 10);
    await tester.tap(find.byKey(ValueKey('tile-${expected.board.target}')));
    await tester.pump();
    expect(find.text('Points · Temps écoulé'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
  });
}
