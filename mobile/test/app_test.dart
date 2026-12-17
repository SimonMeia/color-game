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
      final expected = ClassicGame(Random(42));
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

      final expected = ClassicGame(Random(71));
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
    final expected = ClassicGame(Random(19));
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
    final expected = ClassicGame(Random(19));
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
}
