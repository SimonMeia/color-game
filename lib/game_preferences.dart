import 'package:shared_preferences/shared_preferences.dart';

import 'color_packs.dart';
import 'game.dart';
import 'high_scores.dart';

final class GamePreferences {
  const GamePreferences(this._preferences);

  static const _scoresKey = 'top_scores_v1';
  static const _lastGameKey = 'last_game_config';
  static const _colorPackKey = 'color_pack';
  final SharedPreferencesAsync _preferences;

  Future<ColorPack> readColorPack() async =>
      ColorPack.fromId(await _preferences.getString(_colorPackKey));

  Future<void> saveColorPack(ColorPack pack) =>
      _preferences.setString(_colorPackKey, pack.id);

  Future<GameConfig> readLastGame() async {
    final stored = await _preferences.getStringList(_lastGameKey);
    if (stored == null || stored.length != 2) return defaultGameConfig;
    final mode = GameMode.values.asNameMap()[stored.first];
    final board = BoardKind.values.asNameMap()[stored.last];
    if (mode == null || !playableModes.contains(mode) || board == null) {
      return defaultGameConfig;
    }
    return (mode: mode, board: board);
  }

  Future<void> saveLastGame(GameConfig config) => _preferences.setStringList(
    _lastGameKey,
    [config.mode.name, config.board.name],
  );

  Future<List<GameScore>> readScores() async {
    final stored = await _preferences.getStringList(_scoresKey) ?? const [];
    final scores = <GameScore>[];
    for (final value in stored) {
      final fields = value.split(':');
      if (fields.length != 3) continue;
      final mode = GameMode.values.asNameMap()[fields[0]];
      final board = BoardKind.values.asNameMap()[fields[1]];
      final points = int.tryParse(fields[2]);
      if (mode == null || board == null || points == null) continue;
      scores.add((config: (mode: mode, board: board), points: points));
    }
    return scores;
  }

  Future<void> saveScores(
    List<GameScore> entries,
  ) => _preferences.setStringList(_scoresKey, [
    for (final entry in entries)
      '${entry.config.mode.name}:${entry.config.board.name}:${entry.points}',
  ]);

  Future<Map<GameConfig, int>> readRecords() async => {
    for (final mode in playableModes)
      for (final board in BoardKind.values)
        (mode: mode, board: board):
            await _preferences.getInt(_recordKey((mode: mode, board: board))) ??
            0,
  };

  Future<void> saveRecord(GameConfig config, int score) =>
      _preferences.setInt(_recordKey(config), score);

  static String _recordKey(GameConfig config) {
    // Keep the key used by the original timed mode.
    if (config == defaultGameConfig) return 'sprint_record';
    return '${config.mode.name}_${config.board.name}_record';
  }
}
