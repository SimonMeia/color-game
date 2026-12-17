import 'dart:math';

import 'package:flutter/material.dart';

import 'game.dart';

class AnswerFeedback extends StatelessWidget {
  const AnswerFeedback({super.key, required this.answer});

  final Answer? answer;

  @override
  Widget build(BuildContext context) {
    final result = answer;
    return Semantics(
      liveRegion: true,
      child: result == null
          ? const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Touche la case qui change de nuance.',
                textAlign: TextAlign.center,
              ),
            )
          : TweenAnimationBuilder<double>(
              key: ValueKey(result),
              tween: Tween(begin: 0.0, end: 1.0),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 210),
              builder: (context, progress, child) {
                final ease = Curves.easeOutCubic.transform(progress);
                if (result == Answer.correct) {
                  return Transform.translate(
                    offset: Offset(0, 8 * (1 - ease)),
                    child: Transform.scale(
                      scale:
                          0.88 + 0.12 * Curves.easeOutBack.transform(progress),
                      child: child,
                    ),
                  );
                }
                return Transform.translate(
                  offset: Offset(7 * (1 - ease) * sin(4 * pi * progress), 0),
                  child: child,
                );
              },
              child: _AnswerBanner(correct: result == Answer.correct),
            ),
    );
  }
}

class _AnswerBanner extends StatelessWidget {
  const _AnswerBanner({required this.correct});

  final bool correct;

  @override
  Widget build(BuildContext context) {
    final background = correct
        ? const Color(0xffe4eeac)
        : const Color(0xfff4d7cf);
    final foreground = correct
        ? const Color(0xff294212)
        : const Color(0xff782f23);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Icon(
              correct ? Icons.check_circle_rounded : Icons.cancel_rounded,
              color: foreground,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                correct ? 'Bien vu !' : 'Raté !',
                style: TextStyle(
                  color: foreground,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (correct)
              Text(
                '+1 s',
                style: TextStyle(
                  color: foreground,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
