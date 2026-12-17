import 'package:flutter/material.dart';

import 'sprint.dart';

class SprintHud extends StatelessWidget {
  const SprintHud({super.key, required this.time});

  final SprintTime time;

  @override
  Widget build(BuildContext context) {
    final totalSeconds = (time.remaining.inMilliseconds / 1000).ceil();
    final reserveSeconds = (time.reserve.inMilliseconds / 100).ceil() / 10;
    final urgent = time.reserve <= const Duration(milliseconds: 1500);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 540),
      child: Row(
        children: [
          Expanded(
            child: _ClockMeter(
              label: 'Partie',
              value: '$totalSeconds s',
              fraction:
                  time.remaining.inMicroseconds /
                  SprintClock.duration.inMicroseconds,
              color: const Color(0xff575c4d),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: _ClockMeter(
              label: 'Réserve',
              value:
                  '${reserveSeconds.toStringAsFixed(1).replaceAll('.', ',')} s',
              fraction:
                  time.reserve.inMicroseconds /
                  SprintClock.capacity.inMicroseconds,
              color: urgent ? const Color(0xffa74632) : const Color(0xff577321),
            ),
          ),
        ],
      ),
    );
  }
}

class _ClockMeter extends StatelessWidget {
  const _ClockMeter({
    required this.label,
    required this.value,
    required this.fraction,
    required this.color,
  });

  final String label;
  final String value;
  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Row(
        children: [
          Expanded(child: Text(label)),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
      const SizedBox(height: 5),
      ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: ExcludeSemantics(
          child: LinearProgressIndicator(
            value: fraction,
            minHeight: 6,
            color: color,
            backgroundColor: const Color(0xffe2e1d6),
          ),
        ),
      ),
    ],
  );
}
