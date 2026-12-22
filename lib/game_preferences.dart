import 'package:shared_preferences/shared_preferences.dart';

import 'color_packs.dart';
import 'game.dart';

final class GamePreferences {
  const GamePreferences(this._preferences);

  static const _legacyScoresKey = 'top_scores_v1';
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

  Future<Map<GameConfig, int>> readRecords() async {
    final records = <GameConfig, int>{};
    for (final mode in playableModes) {
      for (final board in BoardKind.values) {
        final config = (mode: mode, board: board);
        records[config] = await _preferences.getInt(_recordKey(config)) ?? 0;
      }
    }

    // The former top three was written before the per-board record.
    // Keep the better value if the second write never completed.
    final legacy =
        await _preferences.getStringList(_legacyScoresKey) ?? const [];
    for (final value in legacy) {
      final fields = value.split(':');
      if (fields.length != 3) continue;
      final mode = GameMode.values.asNameMap()[fields[0]];
      final board = BoardKind.values.asNameMap()[fields[1]];
      final score = int.tryParse(fields[2]);
      if (mode == null || board == null || score == null) continue;
      final config = (mode: mode, board: board);
      final best = records[config];
      if (best != null && score > best) records[config] = score;
    }
    return records;
  }

  Future<void> saveRecord(GameConfig config, int score) =>
      _preferences.setInt(_recordKey(config), score);

  static String _recordKey(GameConfig config) {
    // Keep the key used by the original timed mode.
    if (config == defaultGameConfig) return 'sprint_record';
    return '${config.mode.name}_${config.board.name}_record';
  }
}
