import 'dart:math';

import 'package:flutter/material.dart';

import 'color_packs.dart';

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.pack,
    required this.onPlay,
    required this.onScores,
    required this.onPersonalize,
  });

  final ColorPack pack;
  final VoidCallback onPlay;
  final VoidCallback onScores;
  final VoidCallback onPersonalize;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final compact = constraints.maxHeight < 660;
      return SingleChildScrollView(
        padding: const EdgeInsets.all(22),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: max(0, constraints.maxHeight - 44),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 368),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox.square(
                    dimension: compact ? 100 : 146,
                    child: ExcludeSemantics(
                      child: CustomPaint(painter: _Logo(pack)),
                    ),
                  ),
                  SizedBox(height: compact ? 16 : 28),
                  const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Color Game',
                      style: TextStyle(
                        fontSize: 50,
                        height: 1.08,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -2.3,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Repère la nuance différente.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xff565b51),
                      fontSize: 17,
                      height: 1.3,
                    ),
                  ),
                  SizedBox(height: compact ? 22 : 40),
                  FilledButton.icon(
                    onPressed: onPlay,
                    icon: const Icon(Icons.play_arrow_rounded, size: 28),
                    label: const Text(
                      'Jouer',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(62),
                    ),
                  ),
                  SizedBox(height: compact ? 12 : 20),
                  _MenuButton(
                    label: 'Meilleurs scores',
                    icon: Icons.emoji_events_rounded,
                    foreground: const Color(0xff965407),
                    background: const Color(0xffffe6a9),
                    onPressed: onScores,
                  ),
                  const SizedBox(height: 10),
                  _MenuButton(
                    label: 'Personnalisation',
                    icon: Icons.palette_rounded,
                    foreground: const Color(0xff7045a0),
                    background: const Color(0xffede1fc),
                    onPressed: onPersonalize,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _MenuButton extends StatelessWidget {
  const _MenuButton({
    required this.label,
    required this.icon,
    required this.background,
    required this.foreground,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final Color background;
  final Color foreground;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xfffffef9),
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      side: const BorderSide(color: Color(0xffdeded3)),
      borderRadius: BorderRadius.circular(20),
    ),
    child: InkWell(
      onTap: onPressed,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
        child: Row(
          spacing: 13,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Padding(
                padding: const EdgeInsets.all(9),
                child: Icon(icon, color: foreground, size: 23),
              ),
            ),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Color(0xff73776c)),
          ],
        ),
      ),
    ),
  );
}

class _Logo extends CustomPainter {
  const _Logo(this.pack);

  final ColorPack pack;

  @override
  void paint(Canvas canvas, Size size) {
    final (base, accent) = paletteColorPair(
      pack.colors.last,
      pack == ColorPack.pastel ? -.18 : .2,
    );
    canvas.scale(size.width / 144);
    for (var i = 0; i < 9; i++) {
      final highlighted = i == 2;
      canvas.save();
      canvas.translate(22 + 50.0 * (i % 3), 22 + 50.0 * (i ~/ 3));
      if (highlighted) {
        canvas.translate(6, -6);
        canvas.rotate(.16);
      }
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-22, -22, 44, 44),
          const Radius.circular(11),
        ),
        Paint()..color = Color(highlighted ? accent : base),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Logo oldDelegate) => pack != oldDelegate.pack;
}
