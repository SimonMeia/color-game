import 'package:flutter/material.dart';

import 'sprint.dart';

class SprintHud extends StatelessWidget {
  const SprintHud({super.key, required this.time});

  final Duration time;

  @override
  Widget build(BuildContext context) {
    final seconds = (time.inMicroseconds / 100000).ceil() / 10;
    final value = seconds.toStringAsFixed(1).replaceAll('.', ',');
    final urgent = time <= const Duration(seconds: 2);
    final color = urgent ? const Color(0xffa74632) : const Color(0xff577321);
    final fraction =
        (time.inMicroseconds / SprintClock.startingTime.inMicroseconds).clamp(
          0.0,
          1.0,
        );

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 540),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Temps restant'),
              Text(
                '$value s',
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
      ),
    );
  }
}
