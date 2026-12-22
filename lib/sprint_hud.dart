import 'package:flutter/material.dart';

import 'game.dart';

class ClockHud extends StatelessWidget {
  const ClockHud({
    super.key,
    required this.time,
    required this.limit,
    this.lives,
  });

  final Duration time;
  final Duration limit;
  final int? lives;

  @override
  Widget build(BuildContext context) {
    final precision = lives == null ? 10 : 100;
    final seconds =
        (time.inMicroseconds * precision / 1000000).ceil() / precision;
    final value = seconds
        .toStringAsFixed(lives == null ? 1 : 2)
        .replaceAll('.', ',');
    final urgent = time <= const Duration(seconds: 2);
    final color = urgent ? const Color(0xffa74632) : const Color(0xff577321);
    final fraction = (time.inMicroseconds / limit.inMicroseconds).clamp(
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
              const Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('Temps restant'),
                  ),
                ),
              ),
              const SizedBox(width: 8),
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
          if (lives case final count?) ...[
            const SizedBox(height: 8),
            _SurvivalLives(remaining: count),
          ],
        ],
      ),
    );
  }
}

class _SurvivalLives extends StatelessWidget {
  const _SurvivalLives({required this.remaining});

  final int remaining;

  @override
  Widget build(BuildContext context) => Semantics(
    label: remaining == 1 ? '1 vie restante' : '$remaining vies restantes',
    liveRegion: true,
    child: ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xfff4e6df),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 7,
            children: [
              for (var index = 0; index < GameSession.startingLives; index++)
                AnimatedScale(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 160),
                  scale: index < remaining ? 1 : 0.85,
                  child: Icon(
                    index < remaining
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    size: 25,
                    color: index < remaining
                        ? const Color(0xffaa3c47)
                        : const Color(0xff805e58),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
