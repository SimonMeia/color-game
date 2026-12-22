import 'package:flutter/material.dart';

import 'game.dart';
import 'game_preview.dart';

class ScoresPage extends StatelessWidget {
  const ScoresPage({super.key, required this.records});

  final Map<GameConfig, int> records;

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
                  'Ton record sur chaque plateau',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, color: Color(0xff565b51)),
                ),
                for (final mode in playableModes)
                  _ModeScores(mode: mode, records: records),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _ModeScores extends StatelessWidget {
  const _ModeScores({required this.mode, required this.records});

  final GameMode mode;
  final Map<GameConfig, int> records;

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
                for (final board in BoardKind.values) ...[
                  if (board != BoardKind.values.first)
                    const Divider(height: 1, color: Color(0xffeeede6)),
                  _ScoreRow(
                    board: board,
                    score: records[(mode: mode, board: board)] ?? 0,
                  ),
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
  const _ScoreRow({required this.board, required this.score});

  final BoardKind board;
  final int score;

  @override
  Widget build(BuildContext context) {
    final preview = GamePreview.forBoard(board);
    final hasRecord = score > 0;
    return Semantics(
      label: hasRecord
          ? '${board.label}, $score ${score == 1 ? "point" : "points"}'
          : '${board.label}, aucun score',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          spacing: 12,
          children: [
            CircleAvatar(
              radius: 17,
              backgroundColor: preview.color.withValues(alpha: .1),
              child: Icon(preview.icon, color: preview.color, size: 20),
            ),
            Expanded(
              child: Text(
                board.label,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              hasRecord ? '$score ${score == 1 ? "pt" : "pts"}' : '—',
              style: TextStyle(
                color: hasRecord ? null : const Color(0xff72766a),
                fontSize: 21,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
