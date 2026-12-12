import 'package:flutter/widgets.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_exercise.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_framing.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_gesture.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_stats.dart';

import 'mascot_engine_native.dart'
    if (dart.library.js_interop) 'mascot_engine_web.dart'
    as platform;

/// What the loaded character offers.
class MascotCapabilities {
  const MascotCapabilities({
    this.expressions = const [],
    this.morphs = const [],
    this.gestures = const [],
    this.exercises = const [],
  });

  /// Keys of the expressions the character has (`happy`, `aa`, ...).
  final List<String> expressions;

  /// Names of the character's fine face controls (`cheekPuffLeft`,
  /// `jawOpen`, ...).
  final List<String> morphs;

  /// Keys of the gestures `mascot.js` can play.
  final List<String> gestures;

  /// Keys of the exercises in `exercises.js`.
  final List<String> exercises;
}

/// The character could not be shown.
class MascotLoadException implements Exception {
  const MascotLoadException(this.message);

  final String message;

  @override
  String toString() => 'MascotLoadException: $message';
}

/// Draws one character and moves it.
///
/// On web this is Three.js behind `web/mascot/mascot.js`. The iOS and
/// Android apps show the same character in a WebView. Anywhere else
/// [isSupported] is false and every call does nothing.
abstract class MascotEngine {
  /// False where the character cannot be drawn.
  bool get isSupported;

  /// Completes when the character is on screen, with what it offers. Fails
  /// with a [MascotLoadException] when loading failed.
  ///
  /// Loading starts when the widget from [buildView] is first shown.
  Future<MascotCapabilities> get ready;

  /// The picture of the character. Fills the space it is given and lets
  /// touches through to the widgets around it.
  Widget buildView(BuildContext context);

  /// Sets an expression (`happy`, `aa`, ...) to [value] (0 to 1). The face
  /// moves there smoothly.
  void setExpression(String key, double value);

  /// Sets a fine face control (`cheekPuffLeft`, ...) to [value] (0 to 1).
  /// It adds to what the expressions already do.
  void setMorph(String name, double value);

  /// Brings every expression and fine control back to 0.
  void resetFace();

  /// Points the eyes and head. (-1, -1) is the bottom left of the screen,
  /// (1, 1) the top right, (0, 0) straight at the viewer.
  void setLook(double x, double y);

  /// Lets the eyes follow the pointer again after [setLook].
  void releaseLook();

  /// Plays [gesture] once. Does nothing while an exercise is shown.
  void playGesture(MascotGesture gesture);

  /// Shows [exercise] from its start, in place of whatever the character
  /// was doing.
  ///
  /// [onCount] is called when the character begins a repetition, with 1 for
  /// the first; [onDone] once it has done them all and stands again.
  /// Neither is called after [stopExercise] or after another exercise was
  /// started.
  void playExercise(
    MascotExercise exercise, {
    void Function(int count)? onCount,
    void Function()? onDone,
  });

  /// Lets the character stand again.
  void stopExercise();

  void setFraming(MascotFraming framing);

  /// Draws at most [fps] pictures per second. Fewer pictures cost less.
  void setMaxFps(int fps);

  /// Current drawing cost, or null before the character is ready.
  MascotStats? readStats();

  void dispose();
}

/// Creates the engine for the platform the app runs on.
typedef MascotEngineFactory = MascotEngine Function({MascotFraming framing});

MascotEngine createMascotEngine({MascotFraming framing = MascotFraming.bust}) =>
    platform.createPlatformMascotEngine(framing: framing);
