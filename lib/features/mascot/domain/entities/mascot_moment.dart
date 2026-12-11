import 'package:tutoring/features/mascot/domain/entities/mascot_trigger.dart';

/// A moment at which the mascot makes a short remark: one line, no button,
/// gone again after a few seconds.
///
/// Each moment carries its own rules:
///
/// * [peek]: the remark is made on a screen where the mascot does not
///   stand. It comes out for the remark and leaves again.
/// * [ambient]: nothing the learner did just now asked for it (the mascot
///   talks to itself, reminds, says hello again). Such a remark keeps a
///   longer distance from the last thing the mascot said.
/// * [rest]: how long until the same moment is remarked on again.
/// * [once]: remarked on once per visit (from opening the app or signing in
///   until the page is closed or the user signs out).
enum MascotMoment {
  /// The app was opened and home shows for the first time.
  welcome(reaction: MascotReaction.greet, once: true),

  /// Back on home after another screen.
  homeReturn(
    reaction: MascotReaction.greet,
    ambient: true,
    rest: Duration(minutes: 10),
  ),

  /// A quiz the learner has not finished is due today or tomorrow.
  deadline(reaction: MascotReaction.nod, ambient: true, once: true),

  /// The learner has stayed on home for a while.
  idle(
    reaction: MascotReaction.nod,
    ambient: true,
    rest: Duration(minutes: 5),
  ),

  /// A quiz was started.
  quizStart(reaction: MascotReaction.cheer, peek: true),

  /// A review retry was started.
  reviewStart(reaction: MascotReaction.cheer, peek: true),

  /// A quiz was finished while the mascot may not suggest a stretch.
  quizFinished(reaction: MascotReaction.praise),

  /// The same for a review retry.
  reviewFinished(reaction: MascotReaction.praise),

  /// A note was opened to read.
  noteOpened(
    reaction: MascotReaction.greet,
    peek: true,
    rest: Duration(minutes: 10),
  ),

  /// A class video was opened.
  videoOpened(
    reaction: MascotReaction.greet,
    peek: true,
    rest: Duration(minutes: 10),
  );

  const MascotMoment({
    required this.reaction,
    this.peek = false,
    this.ambient = false,
    this.rest = Duration.zero,
    this.once = false,
  });

  /// How the mascot moves while it makes the remark.
  final MascotReaction reaction;
  final bool peek;
  final bool ambient;
  final Duration rest;
  final bool once;
}

/// Who the mascot is talking to.
enum MascotAudience { student, tutor }

/// How close the nearest deadline of an unfinished quiz is.
enum MascotDeadline { today, tomorrow }

/// The deadline of the quiz that is being started. A quiz with a deadline is
/// what the app has for an assignment.
enum MascotDue {
  /// The quiz has no deadline.
  none,

  /// Due on a later day.
  later,

  /// Due today.
  today,

  /// The deadline has passed.
  overdue,
}
