import 'dart:math';

import 'package:flutter/material.dart';

import 'board_motion.dart';
import 'color_packs.dart';
import 'game.dart';

typedef Appearance = ({ColorPack pack, BoardPattern? pattern});

class PersonalizationPage extends StatefulWidget {
  const PersonalizationPage({
    super.key,
    required this.initial,
    required this.config,
  });

  final Appearance initial;
  final GameConfig config;

  @override
  State<PersonalizationPage> createState() => _PersonalizationPageState();
}

class _PersonalizationPageState extends State<PersonalizationPage>
    with SingleTickerProviderStateMixin {
  final _random = Random();
  late Appearance _selection = widget.initial;
  late Playfield _board = _newBoard();
  late final AnimationController _controller;
  BoardPattern? _activePattern;
  var _direction = BoardMotionDirection.entrance;

  Playfield _newBoard() => GameSession(
    _random,
    config: widget.config,
    colorPack: _selection.pack,
  ).board;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: BoardMotionDirection.duration,
    )..addStatusListener(_onStatus);
  }

  void _preview(Appearance choice) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    _controller.stop();
    setState(() {
      _selection = choice;
      if (reducedMotion) {
        _activePattern = null;
        _board = _newBoard();
        return;
      }
      _activePattern =
          choice.pattern ??
          BoardPattern.values[_random.nextInt(BoardPattern.values.length)];
      _direction = BoardMotionDirection.exit;
    });
    if (!reducedMotion) _controller.forward(from: 0);
  }

  void _onStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    if (_direction == BoardMotionDirection.entrance) {
      setState(() => _activePattern = null);
      return;
    }
    setState(() {
      _board = _newBoard();
      _direction = BoardMotionDirection.entrance;
    });
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _previewArea(double side) {
    final pattern = _activePattern;
    final offsets = pattern == null
        ? null
        : _direction.playfieldOffsets(pattern, _board, widget.config.board);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          label:
              'Aperçu : ${_selection.pack.label}, ${_selection.pattern?.label ?? "Aléatoire"}',
          excludeSemantics: true,
          child: SizedBox.square(
            dimension: side,
            child: Column(
              spacing: 4,
              children: [
                for (var row = 0; row < _board.rows; row++) ...[
                  if (row > 0 && row % _board.groups.first.rows == 0)
                    const SizedBox(height: 2),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 4,
                      children: [
                        for (var col = 0; col < _board.columns; col++) ...[
                          if (col > 0 && col % _board.groups.first.columns == 0)
                            const SizedBox(width: 2),
                          Expanded(child: _tile(row, col, offsets)),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        TextButton.icon(
          onPressed: () => _preview(_selection),
          icon: const Icon(Icons.replay_rounded, size: 19),
          label: const Text('Rejouer l’aperçu'),
        ),
      ],
    );
  }

  Widget _tile(int row, int column, List<double>? offsets) {
    final group = _board.groups.first;
    final groupIndex =
        (row ~/ group.rows) * _board.groupColumns + column ~/ group.columns;
    final cell = (row % group.rows) * group.columns + column % group.columns;
    final tile = DecoratedBox(
      decoration: BoxDecoration(
        color: Color(_board.groups[groupIndex].colorAt(cell)),
        borderRadius: BorderRadius.circular(7),
      ),
    );
    if (offsets == null) return tile;
    return BoardMotionTile(
      progress: _controller,
      offset: offsets[row * _board.columns + column],
      direction: _direction,
      child: tile,
    );
  }

  Widget _choices() => SingleChildScrollView(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Options(
          title: 'Couleurs',
          children: [
            for (final pack in ColorPack.values)
              _Option(
                label: pack.label,
                selected: pack == _selection.pack,
                onTap: () =>
                    _preview((pack: pack, pattern: _selection.pattern)),
                swatches: pack.colors,
              ),
          ],
        ),
        const SizedBox(height: 20),
        _Options(
          title: 'Animations',
          children: [
            for (final pattern in [...BoardPattern.values, null])
              _Option(
                label: pattern?.label ?? 'Aléatoire',
                selected: pattern == _selection.pattern,
                onTap: () =>
                    _preview((pack: _selection.pack, pattern: pattern)),
                pattern: pattern,
              ),
          ],
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      centerTitle: true,
      scrolledUnderElevation: 0,
      title: const Text(
        'Personnalisation',
        style: TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
    body: SafeArea(
      top: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final apply = FilledButton(
                  onPressed: () => Navigator.pop(context, _selection),
                  child: const Text('Appliquer'),
                );
                final height = constraints.maxHeight;
                if (constraints.maxWidth >= 560 && height < 560) {
                  return Row(
                    spacing: 20,
                    children: [
                      Expanded(
                        child: _previewArea(min(200.0, max(68.0, height - 56))),
                      ),
                      Expanded(
                        flex: 2,
                        child: Column(
                          children: [
                            Expanded(child: _choices()),
                            const SizedBox(height: 8),
                            apply,
                          ],
                        ),
                      ),
                    ],
                  );
                }
                final side = (height - 545).clamp(106.0, 240.0);
                return ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 512),
                  child: Column(
                    children: [
                      _previewArea(side),
                      Expanded(child: _choices()),
                      const SizedBox(height: 8),
                      apply,
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    ),
  );
}

class _Options extends StatelessWidget {
  const _Options({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(
        header: true,
        child: Text(
          title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
      ),
      const SizedBox(height: 9),
      LayoutBuilder(
        builder: (context, constraints) {
          final singleColumn =
              constraints.maxWidth < 300 ||
              MediaQuery.textScalerOf(context).scale(15) > 19;
          final width = singleColumn
              ? constraints.maxWidth
              : (constraints.maxWidth - 10) / 2;
          return Wrap(
            spacing: 10,
            runSpacing: 9,
            children: [
              for (final child in children)
                SizedBox(width: width, child: child),
            ],
          );
        },
      ),
    ],
  );
}

class _Option extends StatelessWidget {
  const _Option({
    required this.label,
    required this.selected,
    required this.onTap,
    this.swatches,
    this.pattern,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final List<OklchColor>? swatches;
  final BoardPattern? pattern;

  @override
  Widget build(BuildContext context) => Semantics(
    checked: selected,
    inMutuallyExclusiveGroup: true,
    child: Material(
      clipBehavior: Clip.antiAlias,
      color: selected ? const Color(0xffedf3cc) : const Color(0xfffffef9),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected ? const Color(0xff627534) : const Color(0xffd8d9ce),
          width: selected ? 1.6 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  spacing: 8,
                  children: [
                    if (swatches == null) _PatternIcon(pattern: pattern),
                    Expanded(
                      child: Text(
                        label,
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Icon(
                      selected
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      size: 19,
                      color: selected
                          ? Theme.of(context).colorScheme.onSurface
                          : const Color(0xffa0a397),
                    ),
                  ],
                ),
                if (swatches case final colors?) ...[
                  const SizedBox(height: 8),
                  Row(
                    spacing: 3,
                    children: [
                      for (final color in colors)
                        Expanded(
                          child: Container(
                            height: 15,
                            decoration: BoxDecoration(
                              color: Color(paletteColorPair(color, 0).$1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _PatternIcon extends StatelessWidget {
  const _PatternIcon({required this.pattern});

  final BoardPattern? pattern;

  @override
  Widget build(BuildContext context) {
    final offsets = pattern?.offsets(4);
    if (offsets == null) return const Icon(Icons.shuffle_rounded, size: 26);
    final ink = Theme.of(context).colorScheme.onSurface;
    return SizedBox.square(
      dimension: 26,
      child: Wrap(
        spacing: 2,
        runSpacing: 2,
        children: [
          for (final offset in offsets)
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                color: ink.withValues(alpha: .16 + .84 * (1 - offset)),
                borderRadius: BorderRadius.circular(1.5),
              ),
            ),
        ],
      ),
    );
  }
}
