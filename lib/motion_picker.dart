import 'package:flutter/material.dart';

import 'board_motion.dart';

const _demoSize = 4;

class MotionPicker extends StatefulWidget {
  const MotionPicker({super.key, required this.initialChoice});

  final BoardPattern? initialChoice;

  @override
  State<MotionPicker> createState() => _MotionPickerState();
}

class _MotionPickerState extends State<MotionPicker>
    with SingleTickerProviderStateMixin {
  late BoardPattern? _choice = widget.initialChoice;
  late final AnimationController _controller;
  var _direction = BoardMotionDirection.entrance;
  BoardPattern? _previewPattern;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this)..addStatusListener(_advance);
  }

  void _advance(AnimationStatus status) {
    if (status == AnimationStatus.completed &&
        _direction == BoardMotionDirection.exit) {
      _play(BoardMotionDirection.entrance, _previewPattern!);
    }
  }

  void _playPair() {
    final pattern = _choice ?? (BoardPattern.values.toList()..shuffle()).first;
    _play(BoardMotionDirection.exit, pattern);
  }

  void _play(BoardMotionDirection direction, BoardPattern pattern) {
    if (MediaQuery.disableAnimationsOf(context)) return;
    setState(() {
      _direction = direction;
      _previewPattern = pattern;
    });
    _controller.duration = BoardMotionDirection.duration;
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
    final pattern = _previewPattern;
    final offsets = reducedMotion || pattern == null
        ? null
        : _direction.offsetsFor(pattern, _demoSize);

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
              pattern: _choice,
              onChanged: (pattern) {
                setState(() => _choice = pattern);
                _playPair();
              },
            ),
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: reducedMotion ? null : _playPair,
              icon: const Icon(Icons.replay_rounded),
              label: const Text('Rejouer l’aperçu'),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () =>
                  Navigator.of(context).pop(_choice?.name ?? randomPatternName),
              child: const Text('Appliquer'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PatternDropdown extends StatelessWidget {
  const _PatternDropdown({required this.pattern, required this.onChanged});

  final BoardPattern? pattern;
  final ValueChanged<BoardPattern?> onChanged;

  @override
  Widget build(BuildContext context) => InputDecorator(
    decoration: InputDecoration(
      labelText: 'Transition miroir',
      border: const OutlineInputBorder(),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14),
    ),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: pattern?.name ?? randomPatternName,
        isExpanded: true,
        items: [
          for (final pattern in BoardPattern.values)
            DropdownMenuItem(value: pattern.name, child: Text(pattern.label)),
          const DropdownMenuItem(
            value: randomPatternName,
            child: Text('Aléatoire'),
          ),
        ],
        onChanged: (value) {
          if (value == null) return;
          onChanged(decodeBoardPattern(value));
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
