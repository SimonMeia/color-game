final class SprintClock {
  static const startingTime = Duration(seconds: 10);
  static const bonus = Duration(seconds: 1);

  Duration _remaining = startingTime;

  Duration get remaining => _remaining;
  bool get expired => _remaining == Duration.zero;

  void elapse(Duration elapsed) {
    _remaining = elapsed < _remaining ? _remaining - elapsed : Duration.zero;
  }

  void reward() {
    if (!expired) _remaining += bonus;
  }
}
