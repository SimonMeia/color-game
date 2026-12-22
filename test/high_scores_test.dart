import 'package:color_game/game.dart';
import 'package:color_game/game_dialog.dart';
import 'package:color_game/game_preferences.dart';
import 'package:color_game/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MemoryPreferences extends Fake implements SharedPreferencesAsync {
  final values = <String, Object>{'sprint_record': 10};

  @override
  Future<int?> getInt(String key) async => values[key] as int?;

  @override
  Future<void> setInt(String key, int value) async {
    values[key] = value;
  }

  @override
  Future<List<String>?> getStringList(String key) async =>
      values[key] as List<String>?;
}

void main() {
  const records = {
    (mode: GameMode.survival, board: BoardKind.normal): 4,
    (mode: GameMode.survival, board: BoardKind.twoByTwo): 12,
    (mode: GameMode.survival, board: BoardKind.mirror): 1,
    (mode: GameMode.sprint, board: BoardKind.normal): 10,
    (mode: GameMode.sprint, board: BoardKind.twoByTwo): 6,
    (mode: GameMode.sprint, board: BoardKind.mirror): 22,
  };

  test('six records persist independently and keep the sprint key', () async {
    final store = _MemoryPreferences();
    final preferences = GamePreferences(store);
    for (final entry in records.entries) {
      if (entry.key != defaultGameConfig) {
        await preferences.saveRecord(entry.key, entry.value);
      }
    }
    expect(await preferences.readRecords(), records);
    await preferences.saveRecord(defaultGameConfig, 20);
    expect(store.values['sprint_record'], 20);
    expect(await preferences.readRecords(), {
      ...records,
      defaultGameConfig: 20,
    });
  });

  test(
    'legacy top three only restores higher scores for the same board',
    () async {
      final store = _MemoryPreferences();
      store.values['top_scores_v1'] = <String>[
        'sprint:normal:9',
        'sprint:normal:7',
        'survival:mirror:11',
        'survival:mirror:13',
        'classic:normal:80',
        'invalid',
      ];
      final saved = await GamePreferences(store).readRecords();
      expect(saved, hasLength(6));
      expect(saved[defaultGameConfig], 10);
      expect(saved[(mode: GameMode.survival, board: BoardKind.mirror)], 13);
      expect(saved.values.where((score) => score == 0), hasLength(4));
    },
  );

  testWidgets('each mode lists Normal, 2×2 and Mirror in fixed order', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ColorGameApp(saveRecord: (_, _) async {}, initialRecords: records),
    );
    await tester.tap(find.text('Meilleurs scores'));
    await tester.pumpAndSettle();
    var previousY = 0.0;
    for (final (index, mode) in [GameMode.survival, GameMode.sprint].indexed) {
      final heading = tester.getCenter(find.text(mode.label)).dy;
      expect(heading, greaterThan(previousY));
      previousY = heading;
      for (final board in [
        BoardKind.normal,
        BoardKind.twoByTwo,
        BoardKind.mirror,
      ]) {
        final labels = find.text(board.label);
        expect(labels, findsNWidgets(2));
        final y = tester.getCenter(labels.at(index)).dy;
        final points = records[(mode: mode, board: board)]!;
        final value = find.text('$points ${points == 1 ? "pt" : "pts"}');
        expect(tester.getCenter(value).dy, closeTo(y, 1));
        expect(y, greaterThan(previousY));
        previousY = y;
      }
    }
    await tester.tap(find.text('Jouer').first);
    await tester.pumpAndSettle();
    expect(
      tester.widget<GameDialog>(find.byType(GameDialog)).initialChoice.mode,
      GameMode.survival,
    );
  });
}
