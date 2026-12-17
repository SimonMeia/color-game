import 'package:flutter/widgets.dart';
import 'dart:math';

import 'package:color_game/game.dart';
import 'package:color_game/main.dart';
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
}
