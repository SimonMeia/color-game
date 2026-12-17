import 'dart:math';

import 'package:color_game/board_motion.dart';
import 'package:color_game/game.dart';
import 'package:color_game/main.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'a win saves the record, a miss reveals the answer, replay resets',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final saves = <int>[];
      final expected = GameSession(Random(42));
      await tester.pumpWidget(
        ColorGameApp(
          initialRecord: 0,
          saveRecord: (record) async => saves.add(record),
          random: Random(42),
        ),
      );

      await tester.tap(find.text('Jouer'));
      await tester.pumpAndSettle();
      expect(find.text('Manche 1'), findsOneWidget);

      await tester.tap(find.byKey(ValueKey('tile-${expected.board.target}')));
      await tester.pump();
      expect(find.text('Bien vu !'), findsOneWidget);
      expect(saves, [1]);

      expected.select(expected.board.target);
      expected.nextRound();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text('Manche 2'), findsOneWidget);

      final wrong =
          (expected.board.target + 1) % expected.board.playableCells.length;
      await tester.tap(find.byKey(ValueKey('tile-$wrong')));
      await tester.pump();
      expect(find.text('La case différente est entourée.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('Nouveau record !'), findsOneWidget);

      await tester.tap(find.text('Rejouer'));
      await tester.pumpAndSettle();
      expect(find.text('Manche 1'), findsOneWidget);
      expect(find.text('Score 0'), findsOneWidget);
      expect(find.text('Record 1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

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

      expect(find.text('10 × 10'), findsOneWidget);
      final bottomRight = find.byKey(const ValueKey('tile-99'));
      expect(bottomRight.hitTestable(), findsOneWidget);
      await tester.tap(bottomRight);
      await tester.pump();
      expect(
        find.text(
          expected.board.target == 99
              ? 'Bien vu !'
              : 'La case différente est entourée.',
        ),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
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
    expect(find.text('Score 0'), findsOneWidget);

    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 195));
    final exit = tester.widgetList<BoardMotionTile>(tiles).toList();
    expect(exit.first.direction, BoardMotionDirection.exit);
    expect(exit[2].offset, 0);
    expect(exit[4].offset, 1);
    await tester.pumpAndSettle();
    expect(find.text('Manche 2'), findsOneWidget);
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
        random: Random(19),
      ),
    );
    await tester.tap(find.text('Jouer'));
    await tester.pumpAndSettle();
    final tiles = find.byType(BoardMotionTile);
    for (var score = 0; score < 4; score++) {
      await tester.tap(find.byKey(ValueKey('tile-${expected.board.target}')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 195));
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
  });

  testWidgets('reduced motion skips board transitions', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      ColorGameApp(initialRecord: 0, saveRecord: (_) async {}),
    );
    await tester.tap(find.text('Jouer'));
    await tester.pump();
    expect(find.byType(BoardMotionTile), findsNothing);
    expect(find.text('Manche 1'), findsOneWidget);
  });

  testWidgets(
    'Sprint continues after mistakes and saves only the final score',
    (tester) async {
      var now = Duration.zero;
      final classicSaves = <int>[];
      final sprintSaves = <int>[];
      final expected = GameSession(Random(4), mode: GameMode.sprint);
      await tester.pumpWidget(
        ColorGameApp(
          initialRecord: 17,
          saveRecord: (score) async => classicSaves.add(score),
          saveSprintRecord: (score) async => sprintSaves.add(score),
          now: () => now,
          random: Random(4),
        ),
      );
      await tester.tap(find.text('Sprint · 10 s'));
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
        expect(
          find.text(
            answer == Answer.correct
                ? '+1 point · +1 s'
                : 'Raté, manche suivante !',
          ),
          findsOneWidget,
        );
        expect(sprintSaves, isEmpty);
        expect(find.text(displayedTimes[round]), findsOneWidget);
        expected.select(index);
        expected.nextRound();
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pumpAndSettle();
      }
      expect(find.text('Manche 4'), findsOneWidget);
      expect(find.text('Score 2'), findsOneWidget);
      now += const Duration(seconds: 10);
      await tester.pump(const Duration(milliseconds: 60));
      expect(find.text('Points · Temps écoulé'), findsOneWidget);
      expect(sprintSaves, [2]);
      expect(classicSaves, isEmpty);

      await tester.tap(find.text('Rejouer'));
      await tester.pumpAndSettle();
      expect(find.text('Score 0'), findsOneWidget);
      expect(find.text('Record 2'), findsOneWidget);
      expect(find.text('10,0 s'), findsOneWidget);
      await tester.tap(find.byTooltip('Accueil'));
      await tester.pumpAndSettle();
      expect(find.text('Record 17'), findsOneWidget);
    },
  );

  testWidgets(
    'Sprint pauses the clock in the background and rejects late taps',
    (tester) async {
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
      await tester.tap(find.text('Sprint · 10 s'));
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
    },
  );
}
