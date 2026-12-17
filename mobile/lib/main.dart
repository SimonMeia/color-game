import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'board_motion.dart';
import 'game.dart';
import 'motion_picker.dart';

const _paper = Color(0xfff7f5ee);
const _ink = Color(0xff20231e);
const _muted = Color(0xff565b51);
const _line = Color(0xffd9d8cd);
const _lime = Color(0xffe4eeac);
const _recordKey = 'classic_record';
const _motionKey = 'board_motion';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = SharedPreferencesAsync();
  var record = 0;
  MotionChoice motion = defaultMotionChoice;
  try {
    record = await preferences.getInt(_recordKey) ?? 0;
    final stored = await preferences.getStringList(_motionKey);
    if (stored != null && stored.length == 2) {
      motion = (
        entrance: _decodePattern(stored[0], defaultMotionChoice.entrance),
        exit: _decodePattern(stored[1], defaultMotionChoice.exit),
      );
    }
  } on PlatformException catch (error) {
    debugPrint('Lecture des préférences impossible : ${error.message}');
  }
  runApp(
    ColorGameApp(
      initialRecord: record,
      saveRecord: (record) => preferences.setInt(_recordKey, record),
      initialMotion: motion,
      saveMotion: (motion) => preferences.setStringList(_motionKey, [
        motion.entrance?.name ?? 'random',
        motion.exit?.name ?? 'random',
      ]),
    ),
  );
}

BoardPattern? _decodePattern(String name, BoardPattern fallback) =>
    name == 'random' ? null : BoardPattern.values.asNameMap()[name] ?? fallback;

class ColorGameApp extends StatelessWidget {
  const ColorGameApp({
    super.key,
    required this.initialRecord,
    required this.saveRecord,
    this.initialMotion = defaultMotionChoice,
    this.saveMotion,
    this.random,
  });

  final int initialRecord;
  final Future<void> Function(int) saveRecord;
  final MotionChoice initialMotion;
  final Future<void> Function(MotionChoice)? saveMotion;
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
    required this.saveMotion,
    this.random,
  });

  final int initialRecord;
  final Future<void> Function(int) saveRecord;
  final MotionChoice initialMotion;
  final Future<void> Function(MotionChoice)? saveMotion;
  final Random? random;

  @override
  State<_GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<_GameScreen>
    with SingleTickerProviderStateMixin {
  late final _random = widget.random ?? Random();
  final _motionRandom = Random();
  late MotionChoice _motionChoice = widget.initialMotion;
  late final _motionController = AnimationController(vsync: this)
    ..addStatusListener(_onMotionStatus);
  ({BoardMotionDirection direction, List<double> offsets})? _motion;
  Future<void> _pendingMotionSave = Future.value();
  late int _record = widget.initialRecord;
  _Page _page = _Page.home;
  ClassicGame? _game;
  Timer? _feedback;
  bool _newRecord = false;
  Future<void> _pendingSave = Future.value();

  void _start() {
    _feedback?.cancel();
    setState(() {
      _game = ClassicGame(_random);
      _newRecord = false;
      _page = _Page.playing;
    });
    _animateBoard(BoardMotionDirection.entrance);
  }

  void _goHome() {
    _feedback?.cancel();
    _motionController.stop();
    setState(() {
      _motion = null;
      _page = _Page.home;
    });
  }

  Future<void> _chooseMotion() async {
    final choice = await showModalBottomSheet<MotionChoice>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => MotionPicker(initialChoice: _motionChoice),
    );
    if (!mounted || choice == null) return;
    _motionChoice = choice;
    final save = widget.saveMotion;
    if (save == null) return;
    _pendingMotionSave = _pendingMotionSave.then((_) async {
      try {
        await save(choice);
      } catch (error) {
        debugPrint('Enregistrement des animations impossible : $error');
      }
    });
  }

  void _animateBoard(BoardMotionDirection direction) {
    if (MediaQuery.disableAnimationsOf(context)) {
      if (direction == BoardMotionDirection.exit) _finishRound();
      return;
    }

    final choice = direction == BoardMotionDirection.entrance
        ? _motionChoice.entrance
        : _motionChoice.exit;
    final pattern =
        choice ??
        BoardPattern.values[_motionRandom.nextInt(BoardPattern.values.length)];
    setState(() {
      _motion = (
        direction: direction,
        offsets: pattern.offsets(_game!.board.size),
      );
    });
    _motionController.duration = direction.duration;
    _motionController.forward(from: 0);
  }

  void _onMotionStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    if (_motion?.direction == BoardMotionDirection.exit) {
      _finishRound();
    } else {
      setState(() => _motion = null);
    }
  }

  void _finishRound() {
    final game = _game!;
    final correct = game.answer == Answer.correct;
    setState(() {
      _motion = null;
      if (correct) {
        game.nextRound();
      } else {
        _page = _Page.result;
      }
    });
    if (correct) _animateBoard(BoardMotionDirection.entrance);
  }

  void _select(int index) {
    if (_motion != null) return;
    final game = _game!;
    final answer = game.select(index);
    if (answer == null) return;
    if (answer == Answer.correct) {
      unawaited(HapticFeedback.lightImpact());
      if (game.score > _record) {
        _record = game.score;
        _newRecord = true;
        final record = _record;
        final save = widget.saveRecord;
        _pendingSave = _pendingSave.then((_) async {
          try {
            await save(record);
          } catch (error) {
            debugPrint('Enregistrement du record impossible : $error');
          }
        });
      }
    }
    setState(() {});
    _feedback = Timer(
      answer == Answer.correct
          ? const Duration(milliseconds: 190)
          : const Duration(milliseconds: 700),
      () => _animateBoard(BoardMotionDirection.exit),
    );
  }

  @override
  void dispose() {
    _feedback?.cancel();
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
      const SizedBox(width: 156, height: 156, child: _CoverGrid()),
      const SizedBox(height: 34),
      Text('Trouve la case\ndifférente', style: _titleStyle(context)),
      const SizedBox(height: 14),
      const Text(
        'Une seule case change de nuance.\nCombien en trouveras-tu à la suite ?',
        textAlign: TextAlign.center,
        style: TextStyle(color: _muted, fontSize: 16, height: 1.45),
      ),
      const SizedBox(height: 36),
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
  });

  final ClassicGame game;
  final ValueChanged<int> onSelect;
  final ({BoardMotionDirection direction, List<double> offsets})? motion;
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
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    'Manche ${game.round}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                Text(
                  '${board.size} × ${board.size}',
                  style: const TextStyle(color: _muted),
                ),
                Flexible(
                  child: Text('Score ${game.score}', textAlign: TextAlign.end),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const Divider(height: 1, color: _line),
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
          Semantics(
            liveRegion: true,
            child: Text(
              switch (game.answer) {
                Answer.correct => 'Bien vu !',
                Answer.wrong => 'La case différente est entourée.',
                null => 'Touche la case qui change de nuance.',
              },
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _muted,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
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

    return Semantics(
      label: label,
      button: true,
      enabled: onTap != null,
      child: AnimatedScale(
        scale: selected && !MediaQuery.disableAnimationsOf(context) ? 0.91 : 1,
        duration: const Duration(milliseconds: 110),
        child: Material(
          color: color,
          borderRadius: BorderRadius.circular(radius),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            splashFactory: NoSplash.splashFactory,
            highlightColor: Colors.transparent,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(radius),
                border: reveal
                    ? Border.all(color: foreground, width: 2.5)
                    : null,
              ),
              child: Center(
                child: selected
                    ? Icon(
                        reveal ? Icons.check_rounded : Icons.close_rounded,
                        size: 19,
                        color: foreground,
                      )
                    : null,
              ),
            ),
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
      Text(
        score == 1 ? 'case trouvée' : 'cases trouvées',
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
