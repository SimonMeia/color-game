typedef SprintTime = ({Duration remaining, Duration reserve});

enum SprintEnd { time, reserve }

final class SprintClock {
  static const duration = Duration(seconds: 30);
  static const capacity = Duration(seconds: 5);
  static const bonus = Duration(seconds: 1);

  SprintTime _time = (remaining: duration, reserve: capacity);

  SprintTime get time => _time;

  SprintEnd? elapse(Duration elapsed, {required bool playable}) {
    final remaining = _time.remaining;
    final reserve = _time.reserve;
    final limit = playable && reserve < remaining ? reserve : remaining;
    final consumed = elapsed < limit ? elapsed : limit;
    _time = (
      remaining: remaining - consumed,
      reserve: playable ? reserve - consumed : reserve,
    );
    if (_time.remaining == Duration.zero) return SprintEnd.time;
    if (_time.reserve == Duration.zero) return SprintEnd.reserve;
    return null;
  }

  void reward() {
    final increased = _time.reserve + bonus;
    _time = (
      remaining: _time.remaining,
      reserve: increased > capacity ? capacity : increased,
    );
  }
}
