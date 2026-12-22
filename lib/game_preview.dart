import 'dart:math';

import 'package:flutter/material.dart';

import 'answer_feedback.dart';
import 'board_motion.dart';
import 'game.dart';
import 'sprint_hud.dart';

enum GamePreview {
  survival(
    5,
    Icons.favorite_rounded,
    Color(0xffbb485a),
    'Tu as trois vies. Une erreur ou un chrono à zéro te coûte une vie.',
  ),
  timeAttack(
    19,
    Icons.timer_rounded,
    Color(0xffb45c19),
    'Tu pars avec 10 secondes. Chaque plateau réussi te rend 1 seconde.',
  ),
  normal(
    14,
    Icons.grid_view_rounded,
    Color(0xff3972a7),
    'Touche la seule case dont la nuance est différente.',
  ),
  twoByTwo(
    47,
    Icons.dashboard_rounded,
    Color(0xff147d76),
    'Trouve une case différente dans chacune des quatre mini-grilles.',
  ),
  mirror(
    8,
    Icons.vertical_split_rounded,
    Color(0xff7653a3),
    'Avec deux doigts, touche en même temps la case différente de chaque côté.',
  );

  const GamePreview(this.seed, this.icon, this.color, this.instruction);

  // A fixed seed keeps the gesture and the colors identical on replay.
  final int seed;
  GameConfig get config => (
    mode: this == survival ? GameMode.survival : GameMode.sprint,
    board: switch (this) {
      twoByTwo => BoardKind.twoByTwo,
      mirror => BoardKind.mirror,
      _ => BoardKind.normal,
    },
  );
  final IconData icon;
  final Color color;
  final String instruction;

  String get label => switch (this) {
    survival => GameMode.survival.label,
    timeAttack => GameMode.sprint.label,
    normal => BoardKind.normal.label,
    twoByTwo => BoardKind.twoByTwo.label,
    mirror => BoardKind.mirror.label,
  };

  static GamePreview forMode(GameMode mode) => switch (mode) {
    GameMode.survival => survival,
    GameMode.sprint => timeAttack,
    GameMode.classic => throw ArgumentError('Mode de jeu indisponible'),
  };

  static GamePreview forBoard(BoardKind board) => switch (board) {
    BoardKind.normal => normal,
    BoardKind.twoByTwo => twoByTwo,
    BoardKind.mirror => mirror,
  };
}

class DialogHeading extends StatelessWidget {
  const DialogHeading(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 12, 8, 10),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                letterSpacing: -.6,
              ),
            ),
          ),
        ),
        const CloseButton(),
      ],
    ),
  );
}

class PreviewDialog extends StatefulWidget {
  const PreviewDialog({super.key, required this.preview});

  final GamePreview preview;

  @override
  State<PreviewDialog> createState() => _PreviewDialogState();
}

class _PreviewDialogState extends State<PreviewDialog>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _duration = Duration(milliseconds: 5600);
  late final AnimationController _controller;
  late GameSession _game;
  late List<({int at, VoidCallback action})> _events;
  var _nextEvent = 0;
  var _elapsed = 0;
  var _roundStart = 0;
  bool _resumeOnReturn = false;

  GamePreview get _preview => widget.preview;
  bool get _fourGrids => _preview == GamePreview.twoByTwo;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = AnimationController(
      vsync: this,
      duration: _duration,
      animationBehavior: AnimationBehavior.preserve,
    )..addListener(_advance);
    _replay();
  }

  void _replay() {
    _game = GameSession(Random(_preview.seed), config: _preview.config);
    _elapsed = 0;
    _nextEvent = 0;
    _roundStart = 0;
    _events = [
      if (_fourGrids)
        for (final (group, at) in PreviewBoard.quadrantTaps.indexed)
          (at: at, action: () => _tap(group))
      else ...[
        (at: PreviewBoard.tapTime, action: () => _tap(0)),
        (
          at: PreviewBoard.roundTime,
          action: () {
            _game.nextRound();
            _roundStart = PreviewBoard.roundTime;
          },
        ),
        (
          at: PreviewBoard.roundTime + PreviewBoard.tapTime,
          action: () => _tap(0),
        ),
      ],
    ];
    _controller.forward(from: 0);
  }

  void _tap(int group) {
    final groups = _game.board.groups;
    if (_preview == GamePreview.mirror) {
      _game.selectPair((
        (group: 0, index: groups.first.target),
        (group: 1, index: groups.last.target),
      ));
      return;
    }
    _game.select(PreviewBoard.tapIndex(_game, group), group: group);
  }

  void _elapseTo(int time) {
    _game.elapse(Duration(milliseconds: time - _elapsed));
    _elapsed = time;
  }

  void _advance() {
    final now = (_controller.value * _duration.inMilliseconds).round();
    // Apply taps in order even if a slow frame crosses several events.
    while (_nextEvent < _events.length && _events[_nextEvent].at <= now) {
      final event = _events[_nextEvent++];
      _elapseTo(event.at);
      event.action();
    }
    _elapseTo(now);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (_resumeOnReturn) _controller.forward();
      _resumeOnReturn = false;
    } else if (_controller.isAnimating) {
      _resumeOnReturn = true;
      _controller.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() {
      if (_controller.isCompleted) {
        _replay();
      } else if (_controller.isAnimating) {
        _controller.stop();
      } else {
        _controller.forward();
      }
    });
  }

  Widget _status() => switch (_preview) {
    GamePreview.survival || GamePreview.timeAttack => ClockHud(
      time: _game.remaining,
      limit: _game.timeLimit,
      lives: _preview == GamePreview.survival ? _game.lives : null,
    ),
    GamePreview.twoByTwo => Text('${_game.board.solvedCount}/4'),
    GamePreview.normal || GamePreview.mirror => Text('Score ${_game.score}'),
  };

  // Measure both possible outcomes from the first frame. Their heights depend
  // on the width and the system text scale, and the dialog is vertically centered.
  Widget _feedback() => Stack(
    alignment: Alignment.center,
    children: [
      Opacity(
        opacity: _game.answer == Answer.correct ? 1 : 0,
        child: AnswerBanner(
          correct: true,
          detail: _preview == GamePreview.timeAttack ? '+1 s' : '+1 point',
        ),
      ),
      if (_preview == GamePreview.survival)
        Opacity(
          opacity: _game.answer == Answer.wrong ? 1 : 0,
          child: const AnswerBanner(correct: false, detail: '−1 vie'),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) => Dialog(
    constraints: const BoxConstraints(maxWidth: 420),
    insetPadding: const EdgeInsets.all(16),
    clipBehavior: Clip.antiAlias,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        DialogHeading(_preview.label),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: [
                Text(
                  _preview.instruction,
                  style: const TextStyle(fontSize: 16, height: 1.35),
                ),
                const SizedBox(height: 16),
                AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) => Column(
                    children: [
                      DefaultTextStyle.merge(
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                        child: _status(),
                      ),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: (MediaQuery.sizeOf(context).height * .38)
                              .clamp(210.0, 360.0),
                        ),
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: PreviewBoard(
                            game: _game,
                            milliseconds: _elapsed - _roundStart,
                          ),
                        ),
                      ),
                      _feedback(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 20, 10),
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final (icon, label) = switch (_controller.status) {
                AnimationStatus.completed => (Icons.replay_rounded, 'Revoir'),
                _ when _controller.isAnimating => (
                  Icons.pause_rounded,
                  'Pause',
                ),
                _ => (Icons.play_arrow_rounded, 'Reprendre'),
              };
              return Row(
                children: [
                  IconButton(
                    tooltip: label,
                    onPressed: _toggle,
                    icon: Icon(icon),
                  ),
                  Expanded(
                    child: LinearProgressIndicator(
                      value: _controller.value,
                      minHeight: 5,
                      borderRadius: BorderRadius.circular(8),
                      backgroundColor: const Color(0xffe1e2d7),
                      color: _preview.color,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Text('5,6 s'),
                ],
              );
            },
          ),
        ),
      ],
    ),
  );
}
