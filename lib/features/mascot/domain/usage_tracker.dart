/// Measures how long the app has been used without a break.
///
/// It is fed with moments: every input (touch, mouse, key, a playing video)
/// is one [recordActivity], and the tab being covered or shown again is
/// [setVisible]. It keeps no timer and reads no clock itself, so tests pass
/// whatever times they want.
///
/// * Time between two inputs counts as use.
/// * Time while the tab is covered does not count.
/// * A gap of [breakLength] or more between two inputs, covered or not, is
///   a break: the count starts again from zero.
class UsageTracker {
  UsageTracker({
    this.limit = const Duration(minutes: 25),
    this.breakLength = const Duration(minutes: 5),
  });

  /// Use this long without a break is "long use".
  final Duration limit;

  /// No input for this long is a break.
  final Duration breakLength;

  Duration _used = Duration.zero;
  DateTime? _lastActivityAt;
  DateTime? _hiddenAt;
  Duration _hiddenSinceActivity = Duration.zero;

  /// Time in use up to the last input.
  Duration get used => _used;

  bool get isVisible => _hiddenAt == null;

  /// The user did something at [now]. Ignored while the tab is covered.
  void recordActivity(DateTime now) {
    if (_hiddenAt != null) return;
    final last = _lastActivityAt;
    if (last == null || now.isBefore(last)) {
      _used = Duration.zero;
    } else {
      final gap = now.difference(last);
      if (gap >= breakLength) {
        _used = Duration.zero;
      } else {
        final counted = gap - _hiddenSinceActivity;
        if (!counted.isNegative) _used += counted;
      }
    }
    _hiddenSinceActivity = Duration.zero;
    _lastActivityAt = now;
  }

  /// The tab was covered ([visible] false) or shown again at [now].
  void setVisible(bool visible, DateTime now) {
    final hiddenAt = _hiddenAt;
    if (!visible) {
      _hiddenAt = hiddenAt ?? now;
      return;
    }
    if (hiddenAt == null) return;
    _hiddenAt = null;
    if (now.isAfter(hiddenAt)) {
      _hiddenSinceActivity += now.difference(hiddenAt);
    }
  }

  /// True when the user has been at it for [limit] and is still here at
  /// [now] (not on a break, tab not covered).
  bool isDue(DateTime now) {
    final last = _lastActivityAt;
    if (last == null || _hiddenAt != null || _used < limit) return false;
    return !now.isBefore(last) && now.difference(last) < breakLength;
  }

  /// Starts the count again from zero at [now], keeping the user "here".
  /// Called when the mascot has just suggested a break.
  void restart(DateTime now) {
    _used = Duration.zero;
    _hiddenSinceActivity = Duration.zero;
    if (_hiddenAt == null) _lastActivityAt = now;
  }

  /// Forgets everything (sign-out).
  void reset() {
    _used = Duration.zero;
    _lastActivityAt = null;
    _hiddenSinceActivity = Duration.zero;
  }
}
