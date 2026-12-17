import 'package:color_game/answer_feedback.dart';
import 'package:color_game/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('replacing a fading banner keeps its current opacity', (
    tester,
  ) async {
    final oldId = Object();
    final nextId = Object();

    Future<void> show(Object id, Answer answer, {bool leaving = false}) =>
        tester.pumpWidget(
          MaterialApp(
            home: Center(
              child: SizedBox(
                width: 300,
                child: AnswerFeedback(
                  id: id,
                  answer: answer,
                  leaving: leaving,
                  onDismissed: () => fail(
                    'The interrupted fade must not dismiss the new banner.',
                  ),
                ),
              ),
            ),
          ),
        );

    final opacity = find.descendant(
      of: find.byType(AnswerFeedback),
      matching: find.byType(Opacity),
    );
    await show(oldId, Answer.correct);
    await tester.pumpAndSettle();
    await show(oldId, Answer.correct, leaving: true);
    await tester.pump(const Duration(milliseconds: 90));
    final before = tester.widget<Opacity>(opacity).opacity;
    expect(before, inExclusiveRange(0, 1));

    await show(nextId, Answer.wrong);
    expect(tester.widget<Opacity>(opacity).opacity, closeTo(before, 0.01));
    expect(find.text('Bien vu !'), findsOneWidget);
    expect(find.text('Raté !'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 95));
    final cards = find.descendant(
      of: find.byType(AnswerFeedback),
      matching: find.byType(DecoratedBox),
    );
    expect(cards, findsNWidgets(2));
    expect(
      tester.getRect(cards.last).top - tester.getRect(cards.first).bottom,
      greaterThanOrEqualTo(6),
    );

    await tester.pumpAndSettle();
    expect(find.text('Bien vu !'), findsNothing);
    expect(find.text('Raté !'), findsOneWidget);
  });
}
