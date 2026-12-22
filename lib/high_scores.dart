import 'game.dart';

typedef GameScore = ({GameConfig config, int points});

final class HighScores {
  HighScores({
    required Map<GameConfig, int> records,
    Iterable<GameScore> saved = const [],
  }) {
    for (final entry in saved) {
      add(entry);
    }
    // Older versions kept just the best score for each board.
    for (final record in records.entries) {
      final previous = forMode(record.key.mode);
      if (!previous.any(
        (entry) => entry.config == record.key && entry.points >= record.value,
      )) {
        add((config: record.key, points: record.value));
      }
    }
  }

  static const limit = 3;
  final _scores = <GameMode, List<GameScore>>{};

  List<GameScore> forMode(GameMode mode) => _scores[mode] ?? const [];

  List<GameScore> get snapshot => [
    for (final mode in playableModes) ...forMode(mode),
  ];

  bool add(GameScore entry) {
    final mode = entry.config.mode;
    if (!playableModes.contains(mode) || entry.points <= 0) return false;
    final current = forMode(mode);
    if (current.length == limit && entry.points <= current.last.points) {
      return false;
    }
    final next = [...current, entry]
      ..sort((a, b) => b.points.compareTo(a.points));
    _scores[mode] = List.unmodifiable(next.take(limit));
    return true;
  }
}
