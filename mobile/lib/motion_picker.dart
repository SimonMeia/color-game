import 'package:flutter/material.dart';

import 'board_motion.dart';

typedef MotionChoice = ({BoardPattern? entrance, BoardPattern? exit});

const defaultMotionChoice = (
  entrance: BoardPattern.diagonal,
  exit: BoardPattern.corners,
);
const _demoSize = 4;

class MotionPicker extends StatefulWidget {
  const MotionPicker({super.key, required this.initialChoice});

  final MotionChoice initialChoice;

  @override
  State<MotionPicker> createState() => _MotionPickerState();
}

class _MotionPickerState extends State<MotionPicker>
    with SingleTickerProviderStateMixin {
  late MotionChoice _choice = widget.initialChoice;
  late final _controller = AnimationController(vsync: this)
    ..addStatusListener(_advance);
  var _direction = BoardMotionDirection.entrance;
  List<double>? _offsets;

  void _advance(AnimationStatus status) {
    if (status == AnimationStatus.completed &&
        _direction == BoardMotionDirection.exit) {
      _play(BoardMotionDirection.entrance);
    }
  }

  void _play(BoardMotionDirection direction) {
    if (MediaQuery.disableAnimationsOf(context)) return;
    final pattern = switch (direction) {
      BoardMotionDirection.entrance => _choice.entrance,
      BoardMotionDirection.exit => _choice.exit,
    };
    final resolved = pattern ?? (BoardPattern.values.toList()..shuffle()).first;
    setState(() {
      _direction = direction;
      _offsets = resolved.offsets(_demoSize);
    });
    _controller.duration = direction.duration;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final offsets = reducedMotion ? null : _offsets;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Animations',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 16),
            Center(
              child: ExcludeSemantics(
                child: SizedBox.square(
                  dimension: 128,
                  child: GridView.count(
                    padding: EdgeInsets.zero,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: _demoSize,
                    mainAxisSpacing: 4,
                    crossAxisSpacing: 4,
                    children: [
                      for (
                        var index = 0;
                        index < _demoSize * _demoSize;
                        index++
                      )
                        if (offsets == null)
                          _PreviewTile(index: index)
                        else
                          BoardMotionTile(
                            progress: _controller,
                            offset: offsets[index],
                            direction: _direction,
                            child: _PreviewTile(index: index),
                          ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            _PatternDropdown(
              label: 'Entrée',
              pattern: _choice.entrance,
              onChanged: (pattern) {
                setState(
                  () => _choice = (entrance: pattern, exit: _choice.exit),
                );
                _play(BoardMotionDirection.entrance);
              },
            ),
            const SizedBox(height: 10),
            _PatternDropdown(
              label: 'Sortie',
              pattern: _choice.exit,
              onChanged: (pattern) {
                setState(
                  () => _choice = (entrance: _choice.entrance, exit: pattern),
                );
                _play(BoardMotionDirection.exit);
              },
            ),
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: reducedMotion
                  ? null
                  : () => _play(BoardMotionDirection.exit),
              icon: const Icon(Icons.replay_rounded),
              label: const Text('Rejouer l’aperçu'),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(_choice),
              child: const Text('Appliquer'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PatternDropdown extends StatelessWidget {
  const _PatternDropdown({
    required this.label,
    required this.pattern,
    required this.onChanged,
  });

  final String label;
  final BoardPattern? pattern;
  final ValueChanged<BoardPattern?> onChanged;

  @override
  Widget build(BuildContext context) => InputDecorator(
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14),
    ),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: pattern?.name ?? 'random',
        isExpanded: true,
        items: [
          for (final pattern in BoardPattern.values)
            DropdownMenuItem(value: pattern.name, child: Text(pattern.label)),
          const DropdownMenuItem(value: 'random', child: Text('Aléatoire')),
        ],
        onChanged: (value) {
          if (value == null) return;
          onChanged(
            value == 'random' ? null : BoardPattern.values.byName(value),
          );
        },
      ),
    ),
  );
}

class _PreviewTile extends StatelessWidget {
  const _PreviewTile({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: index == 6 ? const Color(0xffd6a8f3) : const Color(0xffaf76d3),
      borderRadius: BorderRadius.circular(4),
    ),
  );
}
