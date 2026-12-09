import 'package:tutoring/features/mascot/domain/entities/mascot_moment.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_speech.dart';

/// Keeps the mascot's remarks from getting on the learner's nerves.
///
/// It remembers when the mascot last said anything, when each moment was
/// last remarked on and with which line, and answers two questions: may the
/// mascot remark on a moment now ([allows]), and which line should it be
/// ([pick]). Like `UsageTracker` it reads no clock and draws no random
/// number itself, so tests pass whatever they want.
///
/// * Right after the mascot said something ([bubbleClosed]) it says nothing
///   for [eventGap]; a remark nobody asked for ([MascotMoment.ambient])
///   waits [ambientGap].
/// * A moment is not remarked on again within its [MascotMoment.rest], and
///   only once per visit when it is [MascotMoment.once].
/// * The same line is not said twice in a row at one moment.
class RemarkBook {
  /// Quiet after anything the mascot said, before a remark on something the
  /// learner just did.
  static const eventGap = Duration(seconds: 10);

  /// The same, before a remark nobody asked for.
  static const ambientGap = Duration(minutes: 1);

  DateTime? _closedAt;
  final _saidAt = <MascotMoment, DateTime>{};
  final _lastLine = <MascotMoment, String>{};

  /// Whether the mascot may remark on [moment] at [now]. The caller checks
  /// that no bubble is open.
  bool allows(MascotMoment moment, DateTime now) {
    final saidAt = _saidAt[moment];
    if (saidAt != null) {
      if (moment.once) return false;
      if (_within(saidAt, now, moment.rest)) return false;
    }
    final closedAt = _closedAt;
    return closedAt == null ||
        !_within(closedAt, now, moment.ambient ? ambientGap : eventGap);
  }

  /// One of [lines] for [moment], not the one said there last time unless
  /// there is no other. [roll] returns a whole number from 0 up to, not
  /// including, the number it is given.
  MascotSpeech pick(
    MascotMoment moment,
    List<MascotSpeech> lines,
    int Function(int count) roll,
  ) {
    final last = _lastLine[moment];
    final fresh = [
      for (final line in lines)
        if (line.id != last) line,
    ];
    final choice = fresh.isEmpty ? lines : fresh;
    return choice[roll(choice.length).clamp(0, choice.length - 1)];
  }

  /// The mascot said [line] at [moment].
  void said(MascotMoment moment, MascotSpeech line, DateTime now) {
    _saidAt[moment] = now;
    final id = line.id;
    if (id != null) _lastLine[moment] = id;
  }

  /// A bubble, of either kind, closed at [now].
  void bubbleClosed(DateTime now) => _closedAt = now;

  /// Forgets everything (sign-out): the next user starts a new visit.
  void reset() {
    _closedAt = null;
    _saidAt.clear();
    _lastLine.clear();
  }

  /// True while less than [length] has passed from [since] to [now]. A
  /// clock that went backwards counts as enough time passed.
  static bool _within(DateTime since, DateTime now, Duration length) =>
      !now.isBefore(since) && now.difference(since) < length;
}
