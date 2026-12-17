import 'package:color_game/board_motion.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('patterns follow their named direction on a 3×3 board', () {
    expect(BoardPattern.rows.offsets(3), [0, 0, 0, .5, .5, .5, 1, 1, 1]);
    expect(BoardPattern.diagonal.offsets(3), [
      0,
      .25,
      .5,
      .25,
      .5,
      .75,
      .5,
      .75,
      1,
    ]);
    expect(BoardPattern.spiral.offsets(3), [
      6 / 8,
      7 / 8,
      0,
      5 / 8,
      1,
      1 / 8,
      4 / 8,
      3 / 8,
      2 / 8,
    ]);
    final corners = BoardPattern.corners.offsets(3);
    expect([corners[2], corners[6], corners[4]], [0, 0, 1]);
    final center = BoardPattern.center.offsets(3);
    expect([center[4], center[0], center[8]], [0, 1, 1]);
  });

  test('all orders span the whole grid on all classic sizes', () {
    for (final pattern in BoardPattern.values) {
      for (var size = 3; size <= 10; size++) {
        final offsets = pattern.offsets(size);
        expect(offsets, hasLength(size * size));
        expect(offsets, everyElement(inInclusiveRange(0, 1)));
        expect(offsets, containsAll([0.0, 1.0]));
        if (pattern == BoardPattern.spiral) {
          expect(offsets.toSet(), hasLength(size * size));
        }
      }
    }
  });
  test('each entrance reverses its corresponding exit for every size', () {
    for (final pattern in BoardPattern.values) {
      for (var size = 3; size <= 10; size++) {
        final exit = BoardMotionDirection.exit.offsetsFor(pattern, size);
        final entrance = BoardMotionDirection.entrance.offsetsFor(
          pattern,
          size,
        );
        for (var index = 0; index < size * size; index++) {
          expect(entrance[index] + exit[index], closeTo(1, 1e-10));
        }
      }
    }
  });
}
