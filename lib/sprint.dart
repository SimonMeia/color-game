import 'dart:math';

class Countdown {
  Countdown(this.limit) : _remaining = limit;

  final Duration limit;
  Duration _remaining;
  Duration get remaining => _remaining;
  bool get expired => _remaining == Duration.zero;

  void elapse(Duration elapsed) {
    _remaining = elapsed < _remaining ? _remaining - elapsed : Duration.zero;
  }
}

final class SprintClock extends Countdown {
  SprintClock() : super(startingTime);

  static const startingTime = Duration(seconds: 10);
  static const bonus = Duration(seconds: 1);

  void reward() {
    if (!expired) _remaining += bonus;
  }
}

final class SurvivalClock extends Countdown {
  SurvivalClock(
    int levelsCompleted, {
    Duration initialTime = const Duration(seconds: 5),
    Duration minimumTime = const Duration(seconds: 2),
  }) : super(
         Duration(
           milliseconds: max(
             minimumTime.inMilliseconds,
             initialTime.inMilliseconds - 250 * levelsCompleted,
           ),
         ),
       );
}
