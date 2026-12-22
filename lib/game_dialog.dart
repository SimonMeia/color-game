import 'package:flutter/material.dart';

import 'game.dart';
import 'game_preview.dart';

class GameDialog extends StatefulWidget {
  const GameDialog({super.key, required this.initialChoice});

  final GameConfig initialChoice;

  @override
  State<GameDialog> createState() => _GameDialogState();
}

class _GameDialogState extends State<GameDialog> {
  late GameMode _mode = widget.initialChoice.mode;
  late BoardKind _board = widget.initialChoice.board;

  @override
  Widget build(BuildContext context) => Dialog(
    insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    constraints: const BoxConstraints(maxWidth: 420),
    clipBehavior: Clip.antiAlias,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const DialogHeading('Nouvelle partie'),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                const _SectionHeading('Mode'),
                for (final mode in playableModes)
                  _ChoiceRow(
                    preview: GamePreview.forMode(mode),
                    selected: _mode == mode,
                    onSelect: () => setState(() => _mode = mode),
                  ),
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: _SectionHeading('Plateau'),
                ),
                for (final board in BoardKind.values)
                  _ChoiceRow(
                    preview: GamePreview.forBoard(board),
                    selected: _board == board,
                    onSelect: () => setState(() => _board = board),
                  ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(18),
          child: FilledButton(
            onPressed: () =>
                Navigator.pop(context, (mode: _mode, board: _board)),
            child: const Text('Jouer'),
          ),
        ),
      ],
    ),
  );
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: Color(0xff565b51),
      ),
    ),
  );
}

class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.preview,
    required this.selected,
    required this.onSelect,
  });

  final GamePreview preview;
  final bool selected;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final ink = Theme.of(context).colorScheme.onSurface;
    return Material(
      clipBehavior: Clip.antiAlias,
      color: selected ? const Color(0xffedf3cc) : const Color(0xfffffef9),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected ? const Color(0xff627534) : const Color(0xffd8d9ce),
          width: selected ? 1.6 : 1,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              checked: selected,
              inMutuallyExclusiveGroup: true,
              child: InkWell(
                onTap: onSelect,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 64),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    child: Row(
                      spacing: 10,
                      children: [
                        Icon(preview.icon, color: preview.color, size: 25),
                        Expanded(
                          child: Text(
                            preview.label,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(
            height: 28,
            child: VerticalDivider(width: 1, color: Color(0xffd1d4bf)),
          ),
          IconButton(
            tooltip: 'Voir l’aperçu · ${preview.label}',
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => PreviewDialog(preview: preview),
            ),
            style: IconButton.styleFrom(minimumSize: const Size(56, 56)),
            icon: Icon(Icons.lightbulb_outline_rounded, size: 26, color: ink),
          ),
        ],
      ),
    );
  }
}
