import 'package:flutter/material.dart';

import 'game.dart';
import 'game_preview.dart';
import 'high_scores.dart';

class ScoresPage extends StatelessWidget {
  const ScoresPage({super.key, required this.scores});

  final HighScores scores;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      centerTitle: true,
      scrolledUnderElevation: 0,
      title: const Text(
        'Meilleurs scores',
        style: TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
    body: SafeArea(
      top: false,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              spacing: 20,
              children: [
                const Text(
                  'Tes trois meilleures parties par mode',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, color: Color(0xff565b51)),
                ),
                for (final mode in playableModes)
                  _ModeScores(mode: mode, entries: scores.forMode(mode)),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _ModeScores extends StatelessWidget {
  const _ModeScores({required this.mode, required this.entries});

  final GameMode mode;
  final List<GameScore> entries;

  @override
  Widget build(BuildContext context) {
    final preview = GamePreview.forMode(mode);
    return Material(
      color: const Color(0xfffffef9),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: Color(0xffdeded3)),
      ),
      child: Column(
        children: [
          ColoredBox(
            color: mode == GameMode.survival
                ? const Color(0xfffbe2e5)
                : const Color(0xffffe9cd),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 9, 12, 9),
              child: Row(
                spacing: 10,
                children: [
                  Icon(preview.icon, color: preview.color, size: 26),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        mode.label,
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -.5,
                        ),
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => Navigator.pop(context, mode),
                    style: TextButton.styleFrom(
                      backgroundColor: const Color(0xfffffef9),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    icon: const Icon(Icons.play_arrow_rounded, size: 20),
                    label: Text(
                      'Jouer',
                      semanticsLabel: 'Jouer en ${mode.label}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
            child: Column(
              children: [
                for (var rank = 0; rank < HighScores.limit; rank++) ...[
                  if (rank > 0)
                    const Divider(height: 1, color: Color(0xffeeede6)),
                  _ScoreRow(rank: rank, entry: entries.elementAtOrNull(rank)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ScoreRow extends StatelessWidget {
  const _ScoreRow({required this.rank, required this.entry});

  final int rank;
  final GameScore? entry;
  static const _medals = [
    Color(0xffffd673),
    Color(0xffd9e1e9),
    Color(0xffeec29f),
  ];

  @override
  Widget build(BuildContext context) {
    final score = entry;
    final muted = score == null;
    final points = score?.points;
    return Semantics(
      label: score == null
          ? 'Place ${rank + 1} disponible'
          : 'Place ${rank + 1}, ${score.config.board.label}, $points ${points == 1 ? "point" : "points"}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          spacing: 12,
          children: [
            CircleAvatar(
              radius: 17,
              backgroundColor: muted ? const Color(0xffefeee7) : _medals[rank],
              foregroundColor: muted
                  ? const Color(0xff75796d)
                  : Theme.of(context).colorScheme.onSurface,
              child: Text(
                '${rank + 1}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Expanded(
              child: score == null
                  ? Text(
                      rank == 0 ? 'Aucun score' : '—',
                      style: const TextStyle(
                        fontSize: 16,
                        color: Color(0xff72766a),
                      ),
                    )
                  : Text(
                      score.config.board.label,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
            if (points != null)
              Text(
                '$points ${points == 1 ? "pt" : "pts"}',
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
