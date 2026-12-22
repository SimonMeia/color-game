import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'answer_feedback.dart';
import 'board_motion.dart';
import 'color_packs.dart';
import 'game.dart';
import 'game_dialog.dart';
import 'game_preferences.dart';
import 'game_record.dart';
import 'high_scores.dart';
import 'home_page.dart';
import 'mirror_touch.dart';
import 'personalization_page.dart';
import 'scores_page.dart';
import 'sprint_hud.dart';
import 'telemetry.dart';

const _paper = Color(0xfff7f5ee);
const _ink = Color(0xff20231e);
const _muted = Color(0xff565b51);
const _motionKey = 'board_motion';
const _answerHaptics = MethodChannel('dev.meia.color_game/haptics');

Future<void> main() => runWithTelemetry(_launch);

Future<void> _launch() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = SharedPreferencesAsync();
  final gamePreferences = GamePreferences(preferences);
  var records = <GameConfig, int>{};
  var scores = <GameScore>[];
  var choice = defaultGameConfig;
  var colorPack = ColorPack.classic;
  BoardPattern? motion = defaultBoardPattern;
  try {
    records = await gamePreferences.readRecords();
    scores = await gamePreferences.readScores();
    choice = await gamePreferences.readLastGame();
    colorPack = await gamePreferences.readColorPack();
    final stored = await preferences.getStringList(_motionKey);
    // Older builds saved [entrance, exit]. Keep their chosen exit motif.
    motion = decodeBoardPattern(
      stored == null || stored.isEmpty ? null : stored.last,
    );
  } on PlatformException catch (error) {
    debugPrint('Lecture des préférences impossible : ${error.message}');
  }
  runApp(
    ColorGameApp(
      initialScores: scores,
      saveScores: gamePreferences.saveScores,
      initialRecords: records,
      initialChoice: choice,
      saveRecord: gamePreferences.saveRecord,
      saveChoice: gamePreferences.saveLastGame,
      initialColorPack: colorPack,
      saveColorPack: gamePreferences.saveColorPack,
      initialMotion: motion,
      saveMotion: (motion) => preferences.setStringList(_motionKey, [
        motion?.name ?? randomPatternName,
      ]),
    ),
  );
}

class ColorGameApp extends StatelessWidget {
  const ColorGameApp({
    super.key,
    this.initialScores = const [],
    this.saveScores,
    this.initialRecords = const {},
    this.initialChoice = defaultGameConfig,
    required this.saveRecord,
    this.saveChoice,
    this.initialColorPack = ColorPack.classic,
    this.saveColorPack,
    this.now,
    this.initialMotion = defaultBoardPattern,
    this.saveMotion,
    this.random,
  });

  final List<GameScore> initialScores;
  final Future<void> Function(List<GameScore>)? saveScores;
  final Map<GameConfig, int> initialRecords;
  final GameConfig initialChoice;
  final Duration Function()? now;
  final Future<void> Function(GameConfig, int) saveRecord;
  final Future<void> Function(GameConfig)? saveChoice;
  final ColorPack initialColorPack;
  final Future<void> Function(ColorPack)? saveColorPack;
  final BoardPattern? initialMotion;
  final Future<void> Function(BoardPattern?)? saveMotion;
  final Random? random;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Color Game',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: const ColorScheme.light(
          primary: _ink,
          onPrimary: Colors.white,
          surface: _paper,
          onSurface: _ink,
        ),
        scaffoldBackgroundColor: _paper,
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(56),
            textStyle: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
      home: _GameScreen(
        initialScores: initialScores,
        saveScores: saveScores,
        initialRecords: initialRecords,
        initialChoice: initialChoice,
        now: now,
        saveRecord: saveRecord,
        saveChoice: saveChoice,
        initialColorPack: initialColorPack,
        saveColorPack: saveColorPack,
        initialMotion: initialMotion,
        saveMotion: saveMotion,
        random: random,
      ),
    );
  }
}

enum _Page { home, playing, result }

class _GameScreen extends StatefulWidget {
  const _GameScreen({
    required this.initialScores,
    required this.saveScores,
    required this.initialRecords,
    required this.initialChoice,
    required this.saveRecord,
    required this.saveChoice,
    required this.initialColorPack,
    required this.saveColorPack,
    required this.initialMotion,
    required this.now,
    required this.saveMotion,
    this.random,
  });

  final List<GameScore> initialScores;
  final Future<void> Function(List<GameScore>)? saveScores;
  final Map<GameConfig, int> initialRecords;
  final GameConfig initialChoice;
  final Duration Function()? now;
  final Future<void> Function(GameConfig, int) saveRecord;
  final Future<void> Function(GameConfig)? saveChoice;
  final ColorPack initialColorPack;
  final Future<void> Function(ColorPack)? saveColorPack;
  final BoardPattern? initialMotion;
  final Future<void> Function(BoardPattern?)? saveMotion;
  final Random? random;

  @override
  State<_GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<_GameScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final _random = widget.random ?? Random();
  final _motionRandom = Random();
  final _mirrorTouch = MirrorTouch();
  late BoardPattern? _motionChoice = widget.initialMotion;
  late final AnimationController _motionController;
  ({
    BoardMotionDirection direction,
    BoardPattern pattern,
    List<double> offsets,
  })?
  _motion;
  late final _scores = HighScores(
    records: widget.initialRecords,
    saved: widget.initialScores,
  );
  late final _records = Map<GameConfig, int>.of(widget.initialRecords);
  late GameConfig _choice = widget.initialChoice;
  late ColorPack _colorPack = widget.initialColorPack;
  _Page _page = _Page.home;
  GameSession? _game;
  final _stopwatch = Stopwatch()..start();
  final _remaining = ValueNotifier(Duration.zero);
  Timer? _clockTick;
  Duration? _lastClockTick;
  bool _clockReady = false;
  bool _foreground = true;

  Duration get _now => widget.now?.call() ?? _stopwatch.elapsed;

  @override
  void initState() {
    super.initState();
    _motionController = AnimationController(vsync: this)
      ..addStatusListener(_onMotionStatus);
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    _foreground = state == null || state == AppLifecycleState.resumed;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) {
      _resumeClock();
    } else {
      _updateClock();
      _stopClock();
      if (_page == _Page.playing && _game?.config.board == BoardKind.mirror) {
        setState(_mirrorTouch.clear);
      }
    }
  }

  void _resumeClock() {
    if (!_foreground ||
        !_clockReady ||
        _page != _Page.playing ||
        _clockTick != null) {
      return;
    }
    _lastClockTick = _now;
    _clockTick = Timer.periodic(
      const Duration(milliseconds: 50),
      (_) => _updateClock(),
    );
  }

  void _stopClock() {
    _clockTick?.cancel();
    _clockTick = null;
    _lastClockTick = null;
  }

  void _updateClock() {
    final lastTick = _lastClockTick;
    if (lastTick == null) return;
    final now = _now;
    _lastClockTick = now;
    final game = _game!;
    final timeout = game.elapse(now - lastTick);
    _remaining.value = game.remaining;
    if (timeout != null) {
      _showAnswer(timeout, timedOut: true);
    } else if (game.finished) {
      _finishGame();
    }
  }

  void _finishGame() {
    _mirrorTouch.clear();
    _clockReady = false;
    _stopClock();
    _roundTransition?.cancel();
    _motionController.stop();
    final game = _game!;
    recordGameCompleted(game.score);
    final saveScores = widget.saveScores;
    if (_scores.add((config: game.config, points: game.score)) &&
        saveScores != null) {
      final snapshot = _scores.snapshot;
      _savePreference(() => saveScores(snapshot), 'des meilleurs scores');
    }
    if (game.score > (_records[game.config] ?? 0)) {
      _records[game.config] = game.score;
      _newRecord = true;
      _savePreference(
        () => widget.saveRecord(game.config, game.score),
        'du record',
      );
    }
    setState(() {
      _clearBanner();
      _motion = null;
      _page = _Page.result;
    });
  }

  void _boardReady() {
    _updateClock();
    if (_page != _Page.playing) return;
    setState(() => _motion = null);
    _clockReady = true;
    _resumeClock();

    final banner = _banner;
    if (banner == null) return;
    _bannerHold = Timer(const Duration(milliseconds: 500), () {
      if (!identical(_banner?.id, banner.id)) return;
      setState(() {
        if (MediaQuery.disableAnimationsOf(context)) {
          _clearBanner();
        } else {
          _banner = (
            id: banner.id,
            answer: banner.answer,
            message: banner.message,
            detail: banner.detail,
            leaving: true,
          );
        }
      });
    });
  }

  Timer? _roundTransition;
  Timer? _bannerHold;
  ({Object id, Answer answer, String? message, String? detail, bool leaving})?
  _banner;

  void _clearBanner() {
    _bannerHold?.cancel();
    _banner = null;
  }

  Widget _buildFeedback() {
    final banner = _banner;
    if (banner == null) return const SizedBox.shrink();
    return AnswerFeedback(
      id: banner.id,
      answer: banner.answer,
      message: banner.message,
      detail: banner.detail,
      leaving: banner.leaving,
      onDismissed: () {
        if (identical(_banner?.id, banner.id)) setState(_clearBanner);
      },
    );
  }

  bool _newRecord = false;
  Future<void> _pendingSave = Future.value();

  Future<void> _showScores() async {
    final mode = await Navigator.of(context).push<GameMode>(
      MaterialPageRoute(builder: (_) => ScoresPage(scores: _scores)),
    );
    if (mounted && mode != null) await _chooseGame(mode);
  }

  Future<void> _chooseGame([GameMode? mode]) async {
    final choice = await showDialog<GameConfig>(
      context: context,
      builder: (context) => GameDialog(
        initialChoice: (
          mode: mode ?? playableModes.first,
          board: BoardKind.values.first,
        ),
      ),
    );
    if (!mounted || choice == null) return;
    final save = widget.saveChoice;
    if (save != null) {
      _savePreference(() => save(choice), 'de la partie choisie');
    }
    _start(choice);
  }

  void _start(GameConfig choice) {
    _mirrorTouch.clear();
    recordGameStarted();
    _roundTransition?.cancel();
    _stopClock();
    _clockReady = false;
    final game = GameSession(_random, config: choice, colorPack: _colorPack);
    _remaining.value = game.remaining;
    setState(() {
      _clearBanner();
      _choice = choice;
      _game = game;
      _newRecord = false;
      _page = _Page.playing;
    });
    _animateBoard(BoardMotionDirection.entrance);
  }

  void _goHome() {
    _mirrorTouch.clear();
    _roundTransition?.cancel();
    _clockReady = false;
    _stopClock();
    _motionController.stop();
    setState(() {
      _clearBanner();
      _motion = null;
      _page = _Page.home;
    });
  }

  Future<void> _personalize() async {
    final previous = (pack: _colorPack, pattern: _motionChoice);
    final choice = await Navigator.of(context).push<Appearance>(
      MaterialPageRoute(
        builder: (_) => PersonalizationPage(initial: previous, config: _choice),
      ),
    );
    if (!mounted || choice == null || choice == previous) return;
    setState(() {
      _colorPack = choice.pack;
      _motionChoice = choice.pattern;
    });
    final savePack = widget.saveColorPack;
    final saveMotion = widget.saveMotion;
    if (savePack != null && choice.pack != previous.pack) {
      _savePreference(() => savePack(choice.pack), 'des couleurs');
    }
    if (saveMotion != null && choice.pattern != previous.pattern) {
      _savePreference(() => saveMotion(choice.pattern), 'des animations');
    }
  }

  void _animateBoard(
    BoardMotionDirection direction, {
    BoardPattern? pairedPattern,
  }) {
    _mirrorTouch.clear();
    if (MediaQuery.disableAnimationsOf(context)) {
      if (direction == BoardMotionDirection.exit) {
        _finishRound();
      } else {
        _boardReady();
      }
      return;
    }

    final pattern =
        pairedPattern ??
        _motionChoice ??
        BoardPattern.values[_motionRandom.nextInt(BoardPattern.values.length)];
    final game = _game!;
    final offsets = direction.playfieldOffsets(
      pattern,
      game.board,
      game.config.board,
    );
    setState(() {
      _motion = (direction: direction, pattern: pattern, offsets: offsets);
    });
    _motionController.duration = BoardMotionDirection.duration;
    _motionController.forward(from: 0);
  }

  void _onMotionStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    if (_motion?.direction == BoardMotionDirection.exit) {
      _finishRound();
    } else {
      _boardReady();
    }
  }

  void _finishRound() {
    _updateClock();
    if (_page != _Page.playing) return;
    final exitPattern = _motion?.pattern;
    setState(() {
      _motion = null;
      _game!.nextRound();
    });
    _remaining.value = _game!.remaining;
    _animateBoard(BoardMotionDirection.entrance, pairedPattern: exitPattern);
  }

  void _select(CellAddress cell) {
    if (_motion != null || !_foreground) return;
    _updateClock();
    if (_page != _Page.playing) return;
    final game = _game!;
    switch (game.select(cell.index, group: cell.group)) {
      case null:
        return;
      case TileResult.groupSolved:
        setState(() {});
      case TileResult.levelSolved:
        _remaining.value = game.remaining;
        _showAnswer(Answer.correct);
      case TileResult.wrong:
        _showAnswer(Answer.wrong);
    }
  }

  void _mirrorDown(int pointer, CellAddress cell) {
    if (_motion != null || !_foreground || _page != _Page.playing) return;
    _updateClock();
    final game = _game!;
    if (_page != _Page.playing || game.answer != null) return;
    final pair = _mirrorTouch.down(pointer, cell);
    final answer = pair == null ? null : game.selectPair(pair);
    if (answer == null) {
      setState(() {});
      return;
    }
    _remaining.value = game.remaining;
    _showAnswer(answer);
  }

  void _mirrorLeave(int pointer) {
    if (_mirrorTouch.leave(pointer)) setState(() {});
  }

  void _mirrorRelease(int pointer) {
    if (_mirrorTouch.release(pointer)) setState(() {});
  }

  void _showAnswer(Answer answer, {bool timedOut = false}) {
    _mirrorTouch.clear();
    final game = _game!;
    if (game.mode == GameMode.survival) {
      _clockReady = false;
      _stopClock();
    }
    unawaited(_playAnswerHaptic(answer));
    setState(() {
      _bannerHold?.cancel();
      _banner = (
        id: Object(),
        answer: answer,
        message: timedOut ? 'Temps écoulé !' : null,
        detail: switch ((game.mode, answer)) {
          (GameMode.sprint, Answer.correct) => '+1 s',
          (GameMode.survival, Answer.wrong) => '−1 vie',
          _ => null,
        },
        leaving: false,
      );
    });
    _roundTransition = Timer(
      answer == Answer.correct
          ? const Duration(milliseconds: 230)
          : const Duration(milliseconds: 300),
      () {
        _updateClock();
        if (_page != _Page.playing) return;
        if (game.finished) {
          _finishGame();
        } else {
          _animateBoard(BoardMotionDirection.exit);
        }
      },
    );
  }

  Future<void> _playAnswerHaptic(Answer answer) async {
    final correct = answer == Answer.correct;
    try {
      await _answerHaptics.invokeMethod<void>('answer', correct);
    } on MissingPluginException {
      await (correct
          ? HapticFeedback.mediumImpact()
          : HapticFeedback.heavyImpact());
    } on PlatformException catch (error) {
      debugPrint('Retour tactile indisponible : ${error.message}');
    }
  }

  void _savePreference(Future<void> Function() save, String label) {
    _pendingSave = _pendingSave.then((_) async {
      try {
        await save();
      } catch (error) {
        debugPrint('Enregistrement $label impossible : $error');
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopClock();
    _remaining.dispose();
    _roundTransition?.cancel();
    _bannerHold?.cancel();
    _motionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _page == _Page.home,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _page != _Page.home) _goHome();
      },
      child: Scaffold(
        appBar: _page == _Page.home
            ? null
            : AppBar(
                backgroundColor: _paper,
                scrolledUnderElevation: 0,
                automaticallyImplyLeading: false,
                leading: IconButton(
                  tooltip: 'Accueil',
                  onPressed: _goHome,
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
                title: const Text(
                  'Color Game',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                actions: [
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(0, 4, 16, 4),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 144),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: GameRecord(
                            config: _choice,
                            score: _records[_choice] ?? 0,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
        body: SafeArea(
          top: _page == _Page.home,
          child: switch (_page) {
            _Page.home => HomePage(
              pack: _colorPack,
              onScores: _showScores,
              onPlay: _chooseGame,
              onPersonalize: _personalize,
            ),
            _Page.playing => _Play(
              game: _game!,
              onSelect: _select,
              onMirrorDown: _mirrorDown,
              onMirrorLeave: _mirrorLeave,
              onMirrorRelease: _mirrorRelease,
              mirrorTouch: _mirrorTouch,
              motion: _motion,
              progress: _motionController,
              remaining: _remaining,
              feedback: _buildFeedback(),
            ),
            _Page.result => _Result(
              score: _game!.score,
              newRecord: _newRecord,
              mode: _choice.mode,
              onReplay: () => _start(_choice),
            ),
          },
        ),
      ),
    );
  }
}

class _Play extends StatelessWidget {
  const _Play({
    required this.game,
    required this.onSelect,
    required this.onMirrorDown,
    required this.onMirrorLeave,
    required this.onMirrorRelease,
    required this.mirrorTouch,
    required this.motion,
    required this.progress,
    required this.remaining,
    required this.feedback,
  });

  final GameSession game;
  final ValueListenable<Duration> remaining;
  final Widget feedback;
  final ValueChanged<CellAddress> onSelect;
  final void Function(int, CellAddress) onMirrorDown;
  final ValueChanged<int> onMirrorLeave;
  final ValueChanged<int> onMirrorRelease;
  final MirrorTouch mirrorTouch;
  final ({
    BoardMotionDirection direction,
    BoardPattern pattern,
    List<double> offsets,
  })?
  motion;
  final Animation<double> progress;

  static const _groupGap = 12.0;
  bool get _mirror => game.config.board == BoardKind.mirror;
  double get _tileGap => game.board.columns <= 5 ? 5.0 : 3.0;

  @override
  Widget build(BuildContext context) {
    final board = game.board;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
      child: Column(
        children: [
          _ScoreDisplay(
            score: game.score,
            correct: game.answer == Answer.correct,
          ),
          if (game.config.board == BoardKind.twoByTwo) ...[
            const SizedBox(height: 8),
            Semantics(
              label:
                  '${board.solvedCount} mini-grilles sur ${board.groups.length}',
              excludeSemantics: true,
              child: Text(
                '${board.solvedCount}/${board.groups.length}',
                style: const TextStyle(
                  color: _muted,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
          if (_mirror) ...[
            const SizedBox(height: 8),
            const Text(
              'Maintiens les deux cases à la fois.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _muted, fontWeight: FontWeight.w700),
            ),
          ],
          const SizedBox(height: 8),
          ValueListenableBuilder(
            valueListenable: remaining,
            builder: (context, value, child) => ClockHud(
              time: value,
              limit: game.timeLimit,
              lives: game.mode == GameMode.survival ? game.lives : null,
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final horizontalGaps =
                    (board.groupColumns - 1) * _groupGap +
                    (board.columns - board.groupColumns) * _tileGap;
                final verticalGaps =
                    (board.groupRows - 1) * _groupGap +
                    (board.rows - board.groupRows) * _tileGap;
                final tile = min(
                  (min(540.0, constraints.maxWidth) - horizontalGaps) /
                      board.columns,
                  (min(540.0, constraints.maxHeight) - verticalGaps) /
                      board.rows,
                );
                if (tile <= 0) return const SizedBox.shrink();
                return Center(
                  child: SizedBox(
                    width: tile * board.columns + horizontalGaps,
                    height: tile * board.rows + verticalGaps,
                    child: _buildBoard(board),
                  ),
                );
              },
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540, minHeight: 50),
            child: Center(child: feedback),
          ),
        ],
      ),
    );
  }

  Widget _buildBoard(Playfield board) {
    if (board.groups.length == 1) return _buildGroup(board, 0);
    return Column(
      key: ValueKey(board),
      spacing: _groupGap,
      children: [
        for (var row = 0; row < board.groupRows; row++)
          Expanded(
            child: Row(
              spacing: _groupGap,
              children: [
                for (var column = 0; column < board.groupColumns; column++)
                  Expanded(
                    child: _buildGroup(
                      board,
                      row * board.groupColumns + column,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildGroup(Playfield board, int groupIndex) {
    final group = board.groups[groupIndex];
    final singleGroup = board.groups.length == 1;
    final solved = board.isSolved(groupIndex);
    final activeMotion = motion;
    final canTap = !solved && game.answer == null && activeMotion == null;
    final pair = game.pairSelection;
    return GridView.builder(
      key: ValueKey(group),
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: group.columns,
        mainAxisSpacing: _tileGap,
        crossAxisSpacing: _tileGap,
      ),
      itemCount: group.columns * group.rows,
      itemBuilder: (context, index) {
        final cell = (group: groupIndex, index: index);
        final row = index ~/ group.columns + 1;
        final column = index % group.columns + 1;
        final inPair = pair != null && (pair.$1 == cell || pair.$2 == cell);
        final reveal = solved || inPair || (singleGroup && game.answer != null);
        final prefix = switch (game.config.board) {
          BoardKind.normal => '',
          BoardKind.twoByTwo => 'Mini-grille ${groupIndex + 1}, ',
          BoardKind.mirror => groupIndex == 0 ? 'Gauche, ' : 'Droite, ',
        };
        Widget tile = _Tile(
          key: ValueKey(
            singleGroup ? 'tile-$index' : 'tile-$groupIndex-$index',
          ),
          label: '${prefix}Ligne $row, colonne $column',
          color: Color(group.colorAt(index)),
          radius: board.columns <= 5 ? 8 : 4,
          selected: inPair || game.selection == cell,
          reveal: reveal && group.target == index,
          onTap: canTap && !_mirror ? () => onSelect(cell) : null,
          acceptsTouch: canTap && _mirror,
        );
        if (_mirror) tile = _mirrorTile(tile, cell, canTap);
        if (activeMotion == null) return tile;
        return BoardMotionTile(
          progress: progress,
          offset: activeMotion.offsets[board.visualIndex(cell)],
          direction: activeMotion.direction,
          child: tile,
        );
      },
    );
  }

  Widget _mirrorTile(Widget tile, CellAddress cell, bool canTap) =>
      LayoutBuilder(
        builder: (context, constraints) => Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: canTap
              ? (event) {
                  if (event.kind == PointerDeviceKind.touch) {
                    onMirrorDown(event.pointer, cell);
                  }
                }
              : null,
          onPointerMove: (event) {
            if (!constraints.biggest.contains(event.localPosition)) {
              onMirrorLeave(event.pointer);
            }
          },
          onPointerUp: (event) => onMirrorRelease(event.pointer),
          onPointerCancel: (event) => onMirrorRelease(event.pointer),
          child: AnimatedScale(
            scale: mirrorTouch.holds(cell) ? 0.92 : 1,
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 90),
            child: tile,
          ),
        ),
      );
}

class _ScoreDisplay extends StatelessWidget {
  const _ScoreDisplay({required this.score, required this.correct});

  final int score;
  final bool correct;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Score $score',
    excludeSemantics: true,
    child: Column(
      children: [
        const Text(
          'Score',
          style: TextStyle(color: _muted, fontWeight: FontWeight.w700),
        ),
        AnimatedScale(
          scale: correct && !MediaQuery.disableAnimationsOf(context) ? 1.12 : 1,
          duration: const Duration(milliseconds: 170),
          curve: Curves.easeOutCubic,
          child: Text(
            '$score',
            key: const ValueKey('score'),
            style: TextStyle(
              color: correct ? const Color(0xff466014) : _ink,
              fontSize: 48,
              height: 1,
              fontWeight: FontWeight.w900,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    ),
  );
}

class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    required this.label,
    required this.color,
    required this.radius,
    required this.selected,
    required this.reveal,
    required this.onTap,
    this.acceptsTouch = false,
  });

  final String label;
  final Color color;
  final double radius;
  final bool selected;
  final bool reveal;
  final VoidCallback? onTap;
  final bool acceptsTouch;

  @override
  Widget build(BuildContext context) {
    final foreground = color.computeLuminance() > 0.25 ? _ink : Colors.white;
    final icon = reveal
        ? Icons.check_rounded
        : (selected ? Icons.close_rounded : null);

    return Semantics(
      label: switch (icon) {
        Icons.check_rounded => '$label, bonne case',
        Icons.close_rounded => '$label, réponse incorrecte',
        _ => label,
      },
      button: true,
      enabled: onTap != null || acceptsTouch,
      child: Material(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          splashFactory: NoSplash.splashFactory,
          highlightColor: Colors.transparent,
          child: Center(
            child: icon == null
                ? null
                : Icon(icon, size: 22, color: foreground),
          ),
        ),
      ),
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({
    required this.score,
    required this.newRecord,
    required this.mode,
    required this.onReplay,
  });

  final int score;
  final bool newRecord;
  final GameMode mode;
  final VoidCallback onReplay;

  @override
  Widget build(BuildContext context) => _CenteredPage(
    children: [
      Text(
        newRecord ? 'Nouveau record !' : 'Partie terminée',
        style: _titleStyle(context),
      ),
      const SizedBox(height: 20),
      Text(
        '$score',
        style: const TextStyle(
          fontSize: 88,
          height: 1,
          fontWeight: FontWeight.w800,
        ),
      ),
      const SizedBox(height: 12),
      Text(
        mode == GameMode.survival
            ? 'Points · Plus de vies'
            : 'Points · Temps écoulé',
        style: const TextStyle(fontSize: 17, color: _muted),
      ),
      const SizedBox(height: 36),
      FilledButton(onPressed: onReplay, child: const Text('Rejouer')),
    ],
  );
}

TextStyle? _titleStyle(BuildContext context) => Theme.of(context)
    .textTheme
    .headlineLarge
    ?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -1.2, height: 1.04);

class _CenteredPage extends StatelessWidget {
  const _CenteredPage({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: max(0, constraints.maxHeight - 48),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Column(mainAxisSize: MainAxisSize.min, children: children),
          ),
        ),
      ),
    ),
  );
}
