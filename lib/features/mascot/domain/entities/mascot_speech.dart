/// What pressing a button in the speech bubble means.
enum MascotReply {
  /// "할래" / "같이 운동할래": the learner takes the break, and the mascot
  /// shows an exercise to follow.
  accept,

  /// "괜찮아" / "나중에": not now.
  decline,

  /// "다 했어": the exercise is finished.
  done,

  /// "다른 거": show another exercise instead of this one.
  another,
}

/// One button of the speech bubble.
class MascotSpeechAction {
  const MascotSpeechAction({
    required this.reply,
    required this.label,
    this.primary = false,
  });

  final MascotReply reply;
  final String label;

  /// The filled button; the others are outlined.
  final bool primary;
}

/// The two ways the mascot talks.
enum MascotSpeechKind {
  /// Something the learner answers: it has buttons or a close button and
  /// stays until it is answered or closed.
  suggestion,

  /// A short line in passing: no button, and it goes away by itself.
  remark,
}

/// What the speech bubble shows.
///
/// Only [message] is required. An exercise guide fills the rest: [title] is
/// the name of the move, [message] tells the learner to follow along, and
/// [note] says what the move is good for and where that claim comes from.
class MascotSpeech {
  const MascotSpeech({
    required this.message,
    this.id,
    this.title,
    this.note,
    this.actions = const [],
    this.offersStop = false,
  }) : kind = MascotSpeechKind.suggestion;

  /// A short line in passing, see [MascotSpeechKind.remark].
  const MascotSpeech.remark(String this.id, this.message)
    : kind = MascotSpeechKind.remark,
      title = null,
      note = null,
      actions = const [],
      offersStop = false;

  /// Name of the line that never changes, such as `quiz_start.2`, even when
  /// its wording does. The voice file of a line is stored under this name.
  /// Every line in `MascotLines` has one.
  final String? id;

  final MascotSpeechKind kind;
  final String? title;
  final String message;

  /// Small print under the message. A benefit goes here only together with
  /// its source.
  final String? note;

  /// Up to two buttons.
  final List<MascotSpeechAction> actions;

  /// Whether the bubble offers "그만 보기" (hide the mascot for good).
  final bool offersStop;

  bool get isRemark => kind == MascotSpeechKind.remark;
}
