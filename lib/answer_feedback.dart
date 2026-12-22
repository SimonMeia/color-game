import 'dart:math';

import 'package:flutter/material.dart';

import 'game.dart';

enum _FeedbackMotion { entrance, push, exit }

class AnswerFeedback extends StatefulWidget {
  const AnswerFeedback({
    super.key,
    required this.id,
    required this.answer,
    this.message,
    this.detail,
    required this.leaving,
    required this.onDismissed,
  });

  final Object id;
  final Answer answer;
  final String? message;
  final String? detail;
  final bool leaving;
  final VoidCallback onDismissed;

  @override
  State<AnswerFeedback> createState() => _AnswerFeedbackState();
}

class _AnswerFeedbackState extends State<AnswerFeedback>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  var _motion = _FeedbackMotion.entrance;
  ({
    Answer answer,
    String? message,
    String? detail,
    double opacity,
    double offset,
  })?
  _outgoing;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this)
      ..addStatusListener(_finishMotion);
    _animate(_FeedbackMotion.entrance);
  }

  @override
  void didUpdateWidget(AnswerFeedback oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.id, oldWidget.id)) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _outgoing = null;
        _animate(_FeedbackMotion.entrance);
        return;
      }

      final exit = _motion == _FeedbackMotion.exit ? _exitProgress : 0.0;
      // If a replacement interrupts the fade, preserve its current appearance.
      _outgoing = (
        answer: oldWidget.answer,
        message: oldWidget.message,
        detail: oldWidget.detail,
        opacity: 1 - exit,
        offset: -0.22 * exit,
      );
      _animate(_FeedbackMotion.push);
    } else if (widget.leaving && !oldWidget.leaving) {
      _animate(_FeedbackMotion.exit);
    }
  }

  double get _exitProgress => Curves.easeIn.transform(_controller.value);

  void _animate(_FeedbackMotion motion) {
    _motion = motion;
    _controller.duration = Duration(
      milliseconds: motion == _FeedbackMotion.push ? 190 : 150,
    );
    _controller.forward(from: 0);
  }

  void _finishMotion(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    if (_motion == _FeedbackMotion.exit) {
      widget.onDismissed();
    } else if (_outgoing != null) {
      setState(() => _outgoing = null);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final correct = widget.answer == Answer.correct;
    final banner = Semantics(
      liveRegion: true,
      child: AnswerBanner(
        correct: correct,
        message: widget.message,
        detail: widget.detail,
      ),
    );
    if (MediaQuery.disableAnimationsOf(context)) {
      return widget.leaving ? const SizedBox.shrink() : banner;
    }
    return AnimatedBuilder(
      animation: _controller,
      child: banner,
      builder: (context, child) {
        final outgoing = _outgoing;
        if (_motion == _FeedbackMotion.push && outgoing != null) {
          final progress = Curves.easeInOutCubic.transform(_controller.value);
          const gap = 6.0;
          return ClipRect(
            child: Stack(
              alignment: Alignment.center,
              children: [
                Transform.translate(
                  offset: Offset(0, -gap * progress),
                  child: FractionalTranslation(
                    translation: Offset(
                      0,
                      outgoing.offset + (-1 - outgoing.offset) * progress,
                    ),
                    child: Opacity(
                      opacity: outgoing.opacity,
                      child: ExcludeSemantics(
                        child: AnswerBanner(
                          correct: outgoing.answer == Answer.correct,
                          message: outgoing.message,
                          detail: outgoing.detail,
                        ),
                      ),
                    ),
                  ),
                ),
                Transform.translate(
                  offset: Offset(0, gap * (1 - progress)),
                  child: FractionalTranslation(
                    translation: Offset(0, 1 - progress),
                    child: child,
                  ),
                ),
              ],
            ),
          );
        }

        if (_motion == _FeedbackMotion.exit) {
          final progress = _exitProgress;
          return Opacity(
            opacity: 1 - progress,
            child: FractionalTranslation(
              translation: Offset(0, -0.22 * progress),
              child: child,
            ),
          );
        }

        if (_motion != _FeedbackMotion.entrance) return child!;
        final progress = _controller.value;
        final ease = Curves.easeOutCubic.transform(progress);
        final shake = correct ? 0.0 : 7 * (1 - ease) * sin(4 * pi * progress);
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
    );
  }
}

class AnswerBanner extends StatelessWidget {
  const AnswerBanner({
    super.key,
    required this.correct,
    this.message,
    this.detail,
  });

  final bool correct;
  final String? message;
  final String? detail;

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
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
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
                  message ?? (correct ? 'Bien vu !' : 'Raté !'),
                  style: TextStyle(
                    color: foreground,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (detail case final text?) ...[
                const SizedBox(width: 8),
                Text(
                  text,
                  style: TextStyle(
                    color: foreground,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
