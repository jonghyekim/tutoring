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

  /// The learner takes the stretch: cheers.
  cheer,

  /// "Not now" or the bubble was closed: nods.
  nod,

  /// The stretch is done: waves goodbye.
  praise,
}
