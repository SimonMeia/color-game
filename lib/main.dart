import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'answer_feedback.dart';
import 'board_motion.dart';
import 'game.dart';
import 'motion_picker.dart';
import 'sprint.dart';
import 'sprint_hud.dart';
import 'telemetry.dart';

const _paper = Color(0xfff7f5ee);
const _ink = Color(0xff20231e);
const _muted = Color(0xff565b51);
const _lime = Color(0xffe4eeac);
// Keep the key used by the original timed mode so existing records carry over.
const _recordKey = 'sprint_record';
const _motionKey = 'board_motion';
const _answerHaptics = MethodChannel('dev.meia.color_game/haptics');

Future<void> main() => runWithTelemetry(_launch);

Future<void> _launch() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = SharedPreferencesAsync();
  var record = 0;
  BoardPattern? motion = defaultBoardPattern;
  try {
    record = await preferences.getInt(_recordKey) ?? 0;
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
      initialRecord: record,
      saveRecord: (record) => preferences.setInt(_recordKey, record),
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
    required this.initialRecord,
    required this.saveRecord,
    this.now,
    this.initialMotion = defaultBoardPattern,
    this.saveMotion,
    this.random,
  });

  final int initialRecord;
  final Duration Function()? now;
  final Future<void> Function(int) saveRecord;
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
        initialRecord: initialRecord,
        now: now,
        saveRecord: saveRecord,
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
    required this.initialRecord,
    required this.saveRecord,
    required this.initialMotion,
    required this.now,
    required this.saveMotion,
    this.random,
  });

  final int initialRecord;
  final Duration Function()? now;
  final Future<void> Function(int) saveRecord;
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
  late BoardPattern? _motionChoice = widget.initialMotion;
  late final AnimationController _motionController;
  ({
    BoardMotionDirection direction,
    BoardPattern pattern,
    List<double> offsets,
  })?
  _motion;
  Future<void> _pendingMotionSave = Future.value();
  late int _record = widget.initialRecord;
  _Page _page = _Page.home;
  GameSession? _game;
  final _stopwatch = Stopwatch()..start();
  final _sprintTime = ValueNotifier(SprintClock.startingTime);
  SprintClock? _sprintClock;
  Timer? _sprintTick;
  Duration? _lastSprintTick;
  bool _sprintStarted = false;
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
      _resumeSprint();
    } else {
      _updateSprint();
      _stopSprint();
    }
  }

  void _resumeSprint() {
    if (!_foreground ||
        !_sprintStarted ||
        _page != _Page.playing ||
        _sprintTick != null) {
      return;
    }
    _lastSprintTick = _now;
    _sprintTick = Timer.periodic(
      const Duration(milliseconds: 50),
      (_) => _updateSprint(),
    );
  }

  void _stopSprint() {
    _sprintTick?.cancel();
    _sprintTick = null;
    _lastSprintTick = null;
  }

  void _updateSprint() {
    final lastTick = _lastSprintTick;
    if (lastTick == null) return;
    final now = _now;
    _lastSprintTick = now;
    final clock = _sprintClock!;
    clock.elapse(now - lastTick);
    _sprintTime.value = clock.remaining;
    if (!clock.expired) return;
    _stopSprint();
    _roundTransition?.cancel();
    _motionController.stop();
    final score = _game!.score;
    recordGameCompleted(score);
    if (score > _record) {
      _record = score;
      _newRecord = true;
      _saveRecord(widget.saveRecord, score);
    }
    setState(() {
      _clearBanner();
      _motion = null;
      _page = _Page.result;
    });
  }

  void _boardReady() {
    _updateSprint();
    if (_page != _Page.playing) return;
    setState(() => _motion = null);
    _sprintStarted = true;
    _resumeSprint();

    final banner = _banner;
    if (banner == null) return;
    _bannerHold = Timer(const Duration(milliseconds: 500), () {
      if (!identical(_banner?.id, banner.id)) return;
      setState(() {
        if (MediaQuery.disableAnimationsOf(context)) {
          _clearBanner();
        } else {
          _banner = (id: banner.id, answer: banner.answer, leaving: true);
        }
      });
    });
  }

  Timer? _roundTransition;
  Timer? _bannerHold;
  ({Object id, Answer answer, bool leaving})? _banner;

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
      leaving: banner.leaving,
      onDismissed: () {
        if (identical(_banner?.id, banner.id)) setState(_clearBanner);
      },
    );
  }

  bool _newRecord = false;
  Future<void> _pendingSave = Future.value();

  void _start() {
    recordGameStarted();
    _roundTransition?.cancel();
    _stopSprint();
    _sprintStarted = false;
    _sprintClock = SprintClock();
    _sprintTime.value = SprintClock.startingTime;
    setState(() {
      _clearBanner();
      _game = GameSession(_random, mode: GameMode.sprint);
      _newRecord = false;
      _page = _Page.playing;
    });
    _animateBoard(BoardMotionDirection.entrance);
  }

  void _goHome() {
    _roundTransition?.cancel();
    _stopSprint();
    _motionController.stop();
    setState(() {
      _clearBanner();
      _motion = null;
      _page = _Page.home;
    });
  }

  Future<void> _chooseMotion() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => MotionPicker(initialChoice: _motionChoice),
    );
    if (!mounted || choice == null) return;
    final pattern = decodeBoardPattern(choice);
    _motionChoice = pattern;
    final save = widget.saveMotion;
    if (save == null) return;
    _pendingMotionSave = _pendingMotionSave.then((_) async {
      try {
        await save(pattern);
      } catch (error) {
        debugPrint('Enregistrement des animations impossible : $error');
      }
    });
  }

  void _animateBoard(
    BoardMotionDirection direction, {
    BoardPattern? pairedPattern,
  }) {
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
    setState(() {
      _motion = (
        direction: direction,
        pattern: pattern,
        offsets: direction.offsetsFor(pattern, _game!.board.size),
      );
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
    _updateSprint();
    if (_page != _Page.playing) return;
    final exitPattern = _motion?.pattern;
    setState(() {
      _motion = null;
      _game!.nextRound();
    });
    _animateBoard(BoardMotionDirection.entrance, pairedPattern: exitPattern);
  }

  void _select(int index) {
    if (_motion != null || !_foreground) return;
    _updateSprint();
    if (_page != _Page.playing) return;
    final game = _game!;
    final answer = game.select(index);
    if (answer == null) return;
    unawaited(_playAnswerHaptic(answer));
    if (answer == Answer.correct) {
      final clock = _sprintClock!;
      clock.reward();
      _sprintTime.value = clock.remaining;
    }
    setState(() {
      _bannerHold?.cancel();
      _banner = (id: Object(), answer: answer, leaving: false);
    });
    _roundTransition = Timer(
      answer == Answer.correct
          ? const Duration(milliseconds: 230)
          : const Duration(milliseconds: 300),
      () {
        _updateSprint();
        if (_page == _Page.playing) _animateBoard(BoardMotionDirection.exit);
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

  void _saveRecord(Future<void> Function(int) save, int score) {
    _pendingSave = _pendingSave.then((_) async {
      try {
        await save(score);
      } catch (error) {
        debugPrint('Enregistrement du record impossible : $error');
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopSprint();
    _sprintTime.dispose();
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
        appBar: AppBar(
          backgroundColor: _paper,
          scrolledUnderElevation: 0,
          automaticallyImplyLeading: false,
          leading: _page == _Page.home
              ? null
              : IconButton(
                  tooltip: 'Accueil',
                  onPressed: _goHome,
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
          title: const Text(
            'Color Game',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 18),
              child: _Record(value: _record),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: switch (_page) {
            _Page.home => _Welcome(onPlay: _start, onAnimations: _chooseMotion),
            _Page.playing => _Play(
              game: _game!,
              onSelect: _select,
              motion: _motion,
              progress: _motionController,
              sprintTime: _sprintTime,
              feedback: _buildFeedback(),
            ),
            _Page.result => _Result(
              score: _game!.score,
              newRecord: _newRecord,
              onReplay: _start,
            ),
          },
        ),
      ),
    );
  }
}

class _Record extends StatelessWidget {
  const _Record({required this.value});

  final int value;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: _lime,
      borderRadius: BorderRadius.circular(24),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
      child: Text(
        'Record $value',
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
  );
}

class _Welcome extends StatelessWidget {
  const _Welcome({required this.onPlay, required this.onAnimations});

  final VoidCallback onPlay;
  final VoidCallback onAnimations;

  @override
  Widget build(BuildContext context) => _CenteredPage(
    children: [
      const SizedBox(width: 112, height: 112, child: _CoverGrid()),
      const SizedBox(height: 18),
      Text('Trouve la case\ndifférente', style: _titleStyle(context)),
      const SizedBox(height: 10),
      const Text(
        '10 secondes au départ.\nChaque bonne réponse te rend 1 seconde.',
        textAlign: TextAlign.center,
        style: TextStyle(color: _muted, fontSize: 16, height: 1.45),
      ),
      const SizedBox(height: 20),
      FilledButton(onPressed: onPlay, child: const Text('Jouer')),
      const SizedBox(height: 8),
      TextButton.icon(
        onPressed: onAnimations,
        icon: const Icon(Icons.motion_photos_on_outlined),
        label: const Text('Animations'),
      ),
    ],
  );
}

class _CoverGrid extends StatelessWidget {
  const _CoverGrid();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: GridView.count(
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 3,
      mainAxisSpacing: 5,
      crossAxisSpacing: 5,
      children: [
        for (var index = 0; index < 9; index++)
          DecoratedBox(
            decoration: BoxDecoration(
              color: index == 5
                  ? const Color(0xffd6a8f3)
                  : const Color(0xffaf76d3),
              borderRadius: BorderRadius.circular(8),
            ),
          ),
      ],
    ),
  );
}

class _Play extends StatelessWidget {
  const _Play({
    required this.game,
    required this.onSelect,
    required this.motion,
    required this.progress,
    required this.sprintTime,
    required this.feedback,
  });

  final GameSession game;
  final ValueNotifier<Duration> sprintTime;
  final Widget feedback;
  final ValueChanged<int> onSelect;
  final ({
    BoardMotionDirection direction,
    BoardPattern pattern,
    List<double> offsets,
  })?
  motion;
  final Animation<double> progress;

  @override
  Widget build(BuildContext context) {
    final board = game.board;
    final activeMotion = motion;
    final gap = board.size <= 5 ? 5.0 : 3.0;
    final playable = board.playableCells.toSet();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
      child: Column(
        children: [
          _ScoreDisplay(
            score: game.score,
            correct: game.answer == Answer.correct,
          ),
          const SizedBox(height: 8),
          ValueListenableBuilder(
            valueListenable: sprintTime,
            builder: (context, value, child) => SprintHud(time: value),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final side = min(
                  540.0,
                  min(constraints.maxWidth, constraints.maxHeight),
                );
                return Center(
                  child: SizedBox.square(
                    dimension: side,
                    child: GridView.builder(
                      key: ValueKey(board),
                      padding: EdgeInsets.zero,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: board.size,
                        mainAxisSpacing: gap,
                        crossAxisSpacing: gap,
                      ),
                      itemCount: board.size * board.size,
                      itemBuilder: (context, index) {
                        if (!playable.contains(index)) {
                          return const SizedBox.shrink();
                        }
                        final tile = _Tile(
                          key: ValueKey('tile-$index'),
                          label:
                              'Ligne ${index ~/ board.size + 1}, colonne ${index % board.size + 1}',
                          color: Color(board.colorAt(index)),
                          radius: board.size <= 5 ? 8 : 4,
                          selected: game.selection == index,
                          reveal: game.answer != null && board.target == index,
                          onTap: game.answer == null && activeMotion == null
                              ? () => onSelect(index)
                              : null,
                        );
                        if (activeMotion == null) return tile;
                        return BoardMotionTile(
                          progress: progress,
                          offset: activeMotion.offsets[index],
                          direction: activeMotion.direction,
                          child: tile,
                        );
                      },
                    ),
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
  });

  final String label;
  final Color color;
  final double radius;
  final bool selected;
  final bool reveal;
  final VoidCallback? onTap;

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
      enabled: onTap != null,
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
    required this.onReplay,
  });

  final int score;
  final bool newRecord;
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
      const Text(
        'Points · Temps écoulé',
        style: TextStyle(fontSize: 17, color: _muted),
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
