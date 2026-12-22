import 'package:color_game/game.dart';
import 'package:color_game/game_dialog.dart';
import 'package:color_game/game_preferences.dart';
import 'package:color_game/high_scores.dart';
import 'package:color_game/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemoryPreferences extends Fake implements SharedPreferencesAsync {
  final values = <String, Object>{'sprint_record': 10};

  @override
  Future<int?> getInt(String key) async => values[key] as int?;

  @override
  Future<List<String>?> getStringList(String key) async =>
      values[key] as List<String>?;

  @override
  Future<void> setStringList(String key, List<String> value) async {
    values[key] = value;
  }
}

void main() {
  const survival = (mode: GameMode.survival, board: BoardKind.twoByTwo);
  const mirror = (mode: GameMode.sprint, board: BoardKind.mirror);
  test('top three includes repeat games, ties and independent modes', () {
    final scores = HighScores(
      records: {survival: 6, defaultGameConfig: 11, mirror: 12},
    );
    for (final n in [8, 10, 11, 2]) {
      scores.add((config: defaultGameConfig, points: n));
    }
    expect(scores.forMode(GameMode.sprint).map((e) => e.points), [12, 11, 11]);
    expect(scores.forMode(GameMode.survival).single.points, 6);
    expect(scores.add((config: survival, points: 0)), isFalse);
    expect(scores.add((config: mirror, points: 7)), isFalse);
  });

  test(
    'legacy records are included once when preferences are reloaded',
    () async {
      final preferences = GamePreferences(_MemoryPreferences());
      final records = await preferences.readRecords();
      final scores = HighScores(
        records: records,
        saved: await preferences.readScores(),
      );
      expect(scores.snapshot, [(config: defaultGameConfig, points: 10)]);
      scores.add((config: defaultGameConfig, points: 7));
      scores.add((config: survival, points: 4));
      await preferences.saveScores(scores.snapshot);
      final restored = HighScores(
        records: records,
        saved: await preferences.readScores(),
      );
      expect(restored.snapshot, scores.snapshot);
    },
  );

  testWidgets(
    'home opens both leaderboards and a shortcut preselects its mode',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ColorGameApp(
          saveRecord: (_, _) async {},
          initialRecords: const {defaultGameConfig: 12, mirror: 10},
          initialScores: const [(config: defaultGameConfig, points: 11)],
        ),
      );
      await tester.tap(find.text('Meilleurs scores'));
      await tester.pumpAndSettle();
      expect(find.text('Survival'), findsOneWidget);
      expect(find.text('Time Attack'), findsOneWidget);
      expect(find.text('Aucun score'), findsOneWidget);
      expect(find.text('Normal'), findsNWidgets(2));
      expect(find.text('Mirror'), findsOneWidget);
      final ys = [
        for (final score in [12, 11, 10])
          tester.getCenter(find.text('$score pts')).dy,
      ];
      expect(ys[0], lessThan(ys[1]));
      expect(ys[1], lessThan(ys[2]));
      await tester.tap(find.text('Jouer').first);
      await tester.pumpAndSettle();
      expect(
        tester.widget<GameDialog>(find.byType(GameDialog)).initialChoice.mode,
        GameMode.survival,
      );
    },
  );
}
