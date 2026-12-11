/// Why the mascot starts talking on its own.
enum MascotTrigger {
  /// A quiz was finished.
  quizFinished,

  /// A review retry was finished.
  reviewFinished,

  /// The app was used for a long stretch without a break.
  longUse,
}

/// A short reaction of the mascot's body and face.
enum MascotReaction {
  /// Starts talking: waves.
  greet,

  /// Something to look forward to (a quiz is started): cheers.
  cheer,

  /// "Not now" or the bubble was closed: nods.
  nod,

  /// The exercise is done: waves goodbye.
  praise,

  /// Shows an exercise for the learner to follow. The exercise is the
  /// movement; no gesture is played.
  follow,
}
