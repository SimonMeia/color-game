import 'dart:math';

import 'package:flutter/material.dart';

import 'game.dart';

class AnswerFeedback extends StatelessWidget {
  const AnswerFeedback({
    super.key,
    required this.answer,
    required this.leaving,
    required this.onDismissed,
  });

  static const _exitDuration = Duration(milliseconds: 150);

  final Answer answer;
  final bool leaving;
  final VoidCallback onDismissed;

  @override
  Widget build(BuildContext context) {
    final correct = answer == Answer.correct;
    final banner = Semantics(
      liveRegion: true,
      child: _AnswerBanner(correct: correct),
    );
    if (MediaQuery.disableAnimationsOf(context)) {
      return leaving ? const SizedBox.shrink() : banner;
    }

    return AnimatedOpacity(
      opacity: leaving ? 0 : 1,
      duration: _exitDuration,
      curve: Curves.easeIn,
      onEnd: leaving ? onDismissed : null,
      child: AnimatedSlide(
        offset: leaving ? const Offset(0, -0.22) : Offset.zero,
        duration: _exitDuration,
        curve: Curves.easeIn,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.0, end: 1.0),
          duration: const Duration(milliseconds: 150),
          builder: (context, progress, child) {
            final ease = Curves.easeOutCubic.transform(progress);
            final shake = correct
                ? 0.0
                : 7 * (1 - ease) * sin(4 * pi * progress);
            final lift = correct ? 8 * (1 - ease) : 0.0;
            final scale = correct
                ? 0.88 + 0.12 * Curves.easeOutBack.transform(progress)
                : 1.0;
            return Opacity(
              opacity: 0.65 + 0.35 * ease,
              child: Transform.translate(
                offset: Offset(shake, lift),
                child: Transform.scale(scale: scale, child: child),
              ),
            );
          },
          child: banner,
        ),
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
