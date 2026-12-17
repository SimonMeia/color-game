import 'dart:math';

import 'package:flutter/material.dart';

import 'game.dart';

class AnswerFeedback extends StatelessWidget {
  const AnswerFeedback({super.key, required this.answer});

  final Answer? answer;

  @override
  Widget build(BuildContext context) {
    final result = answer;
    if (result == null) return const SizedBox.shrink();

    final correct = result == Answer.correct;
    final banner = Semantics(
      liveRegion: true,
      child: _AnswerBanner(correct: correct),
    );
    if (MediaQuery.disableAnimationsOf(context)) return banner;

    return TweenAnimationBuilder<double>(
      key: ValueKey(result),
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 360),
      builder: (context, progress, child) {
        if (progress == 1) return const SizedBox.shrink();

        final entrance = const Interval(0, 0.42).transform(progress);
        final exit = const Interval(
          0.64,
          1,
          curve: Curves.easeInCubic,
        ).transform(progress);
        final ease = Curves.easeOutCubic.transform(entrance);
        final shake = correct ? 0.0 : 7 * (1 - ease) * sin(4 * pi * entrance);
        final lift = correct ? 8 * (1 - ease) : 0.0;
        final scale = correct
            ? 0.88 + 0.12 * Curves.easeOutBack.transform(entrance)
            : 1.0;

        return Opacity(
          opacity: (0.65 + 0.35 * ease) * (1 - exit),
          child: Transform.translate(
            offset: Offset(shake, lift - 10 * exit),
            child: Transform.scale(
              scale: scale * (1 - 0.07 * exit),
              child: child,
            ),
          ),
        );
      },
      child: banner,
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
