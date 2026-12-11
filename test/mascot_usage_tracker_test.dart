import 'package:flutter_test/flutter_test.dart';
import 'package:tutoring/features/mascot/domain/usage_tracker.dart';

final _start = DateTime(2026, 12, 6, 14);

DateTime _at({int minutes = 0, int seconds = 0}) =>
    _start.add(Duration(minutes: minutes, seconds: seconds));

/// One input a minute from minute [from] to minute [to], both included.
void _useEveryMinute(UsageTracker tracker, {required int from, required int to}) {
  for (var minute = from; minute <= to; minute++) {
    tracker.recordActivity(_at(minutes: minute));
  }
}

void main() {
  test('25 minutes of steady use is long use', () {
    final tracker = UsageTracker();
    _useEveryMinute(tracker, from: 0, to: 24);
    expect(tracker.used, const Duration(minutes: 24));
    expect(tracker.isDue(_at(minutes: 24)), isFalse);

    tracker.recordActivity(_at(minutes: 25));
    expect(tracker.used, const Duration(minutes: 25));
    expect(tracker.isDue(_at(minutes: 25)), isTrue);
  });

  test('a pause shorter than the break length still counts as use', () {
    final tracker = UsageTracker();
    tracker.recordActivity(_at());
    // Reading without touching anything for 4 minutes 59 seconds.
    tracker.recordActivity(_at(minutes: 4, seconds: 59));
    expect(tracker.used, const Duration(minutes: 4, seconds: 59));
  });

  test('5 minutes without input is a break: the count starts again', () {
    final tracker = UsageTracker();
    _useEveryMinute(tracker, from: 0, to: 20);
    expect(tracker.used, const Duration(minutes: 20));

    tracker.recordActivity(_at(minutes: 25));
    expect(tracker.used, Duration.zero);
    _useEveryMinute(tracker, from: 26, to: 30);
    expect(tracker.used, const Duration(minutes: 5));
  });

  test('long use is not due while the user is away', () {
    final tracker = UsageTracker();
    _useEveryMinute(tracker, from: 0, to: 25);
    expect(tracker.isDue(_at(minutes: 25)), isTrue);
    // Walked away right after: still due for a while, then not.
    expect(tracker.isDue(_at(minutes: 29)), isTrue);
    expect(tracker.isDue(_at(minutes: 30)), isFalse);
  });

  test('time with the tab covered does not count', () {
    final tracker = UsageTracker();
    _useEveryMinute(tracker, from: 0, to: 10);
    tracker.setVisible(false, _at(minutes: 10));
    expect(tracker.isVisible, isFalse);
    // Inputs cannot arrive while covered; one that does is ignored.
    tracker.recordActivity(_at(minutes: 11));
    tracker.setVisible(true, _at(minutes: 13));
    tracker.recordActivity(_at(minutes: 13, seconds: 30));

    // 10 minutes before + 30 seconds after; the 3 covered minutes are out.
    expect(tracker.used, const Duration(minutes: 10, seconds: 30));
  });

  test('the tab covered for 5 minutes or more is a break', () {
    final tracker = UsageTracker();
    _useEveryMinute(tracker, from: 0, to: 10);
    tracker.setVisible(false, _at(minutes: 10));
    tracker.setVisible(true, _at(minutes: 15));
    tracker.recordActivity(_at(minutes: 15, seconds: 1));
    expect(tracker.used, Duration.zero);
  });

  test('long use is not due while the tab is covered', () {
    final tracker = UsageTracker();
    _useEveryMinute(tracker, from: 0, to: 25);
    tracker.setVisible(false, _at(minutes: 25, seconds: 10));
    expect(tracker.isDue(_at(minutes: 25, seconds: 20)), isFalse);
    tracker.setVisible(true, _at(minutes: 26));
    expect(tracker.isDue(_at(minutes: 26)), isTrue);
  });

  test('restart counts from zero and keeps the user here', () {
    final tracker = UsageTracker();
    _useEveryMinute(tracker, from: 0, to: 25);
    tracker.restart(_at(minutes: 25));
    expect(tracker.used, Duration.zero);
    expect(tracker.isDue(_at(minutes: 25)), isFalse);

    _useEveryMinute(tracker, from: 26, to: 49);
    expect(tracker.isDue(_at(minutes: 49)), isFalse);
    tracker.recordActivity(_at(minutes: 50));
    expect(tracker.isDue(_at(minutes: 50)), isTrue);
  });

  test('reset forgets the user', () {
    final tracker = UsageTracker();
    _useEveryMinute(tracker, from: 0, to: 25);
    tracker.reset();
    expect(tracker.used, Duration.zero);
    expect(tracker.isDue(_at(minutes: 25)), isFalse);
  });

  test('a clock that jumps back starts the count again', () {
    final tracker = UsageTracker();
    _useEveryMinute(tracker, from: 10, to: 20);
    tracker.recordActivity(_at(minutes: 5));
    expect(tracker.used, Duration.zero);
  });

  test('limit and break length can be changed', () {
    final tracker = UsageTracker(
      limit: const Duration(minutes: 2),
      breakLength: const Duration(seconds: 30),
    );
    for (var second = 0; second <= 120; second += 20) {
      tracker.recordActivity(_at(seconds: second));
    }
    expect(tracker.isDue(_at(seconds: 120)), isTrue);
    tracker.recordActivity(_at(seconds: 150));
    expect(tracker.used, Duration.zero);
  });
}
