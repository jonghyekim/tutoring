import 'package:flutter/foundation.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_exercise.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_expression.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_framing.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_gesture.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_mood.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_stats.dart';
import 'package:tutoring/features/mascot/presentation/services/mascot_engine.dart';

enum MascotStatus {
  /// The character cannot be drawn on this platform.
  unsupported,
  loading,
  ready,
  failed,
}

/// Holds one character and what its face currently shows.
///
/// Create it with an engine, show the engine's view (see `MascotView`), and
/// call [start]. Listeners are told when the status, the face values or the
/// stats change.
class MascotController extends ChangeNotifier {
  MascotController(this.engine, {MascotFraming framing = MascotFraming.bust})
    : _framing = framing,
      _status =
          engine.isSupported ? MascotStatus.loading : MascotStatus.unsupported;

  final MascotEngine engine;

  MascotStatus _status;
  MascotCapabilities _capabilities = const MascotCapabilities();
  final _expressionValues = <MascotExpression, double>{};
  final _morphValues = <String, double>{};
  MascotMood? _mood = MascotMood.neutral;
  MascotFraming _framing;
  int _maxFps = 60;
  MascotStats? _stats;
  MascotExercise? _exercise;
  MascotExercise? _finishedExercise;
  int _exerciseCount = 0;

  /// Goes up with every exercise started or stopped, so that what an
  /// earlier one still reports is not taken for the current one.
  int _exerciseRun = 0;
  bool _disposed = false;

  MascotStatus get status => _status;
  bool get isReady => _status == MascotStatus.ready;

  /// Expressions this character has, in the order of [MascotExpression].
  List<MascotExpression> get expressions => [
    for (final expression in MascotExpression.values)
      if (_capabilities.expressions.contains(expression.key)) expression,
  ];

  /// Fine face controls of the character, in the character's own order.
  List<String> get morphs => _capabilities.morphs;

  List<MascotGesture> get gestures => [
    for (final gesture in MascotGesture.values)
      if (_capabilities.gestures.contains(gesture.key)) gesture,
  ];

  /// Exercises this character can show, in the order of [MascotExercise].
  List<MascotExercise> get exercises => [
    for (final exercise in MascotExercise.values)
      if (_capabilities.exercises.contains(exercise.key)) exercise,
  ];

  /// The exercise the character is showing, or null when it just stands.
  MascotExercise? get exercise => _exercise;

  /// Which repetition of [exercise] the character is on: 0 while it gets
  /// ready, then 1, 2, ... up to [MascotExercise.reps].
  int get exerciseCount => _exerciseCount;

  /// The exercise the character has done to its end and not followed with
  /// another; null while it shows one and after [stopExercise].
  MascotExercise? get finishedExercise => _finishedExercise;

  /// The mood last applied, or null once a slider changed the face by hand.
  MascotMood? get mood => _mood;
  MascotFraming get framing => _framing;
  int get maxFps => _maxFps;
  MascotStats? get stats => _stats;

  double expressionValue(MascotExpression expression) =>
      _expressionValues[expression] ?? 0;

  double morphValue(String name) => _morphValues[name] ?? 0;

  /// Waits for the character to load. Safe to call once after creation.
  Future<void> start() async {
    if (!engine.isSupported) return;
    try {
      final capabilities = await engine.ready;
      if (_disposed) return;
      _capabilities = capabilities;
      _status = MascotStatus.ready;
    } on MascotLoadException {
      if (_disposed) return;
      _status = MascotStatus.failed;
    }
    notifyListeners();
  }

  /// Shows [mood]: sets every expression to the mood's value and clears the
  /// fine controls.
  void applyMood(MascotMood mood) {
    _mood = mood;
    _morphValues.clear();
    engine.resetFace();
    _expressionValues.clear();
    for (final expression in expressions) {
      final value = mood.valueOf(expression);
      if (value == 0) continue;
      _expressionValues[expression] = value;
      engine.setExpression(expression.key, value);
    }
    notifyListeners();
  }

  void setExpression(MascotExpression expression, double value) {
    _mood = null;
    _expressionValues[expression] = value;
    engine.setExpression(expression.key, value);
    notifyListeners();
  }

  void setMorph(String name, double value) {
    _mood = null;
    _morphValues[name] = value;
    engine.setMorph(name, value);
    notifyListeners();
  }

  void play(MascotGesture gesture) => engine.playGesture(gesture);

  /// Shows [exercise] from its start. Listeners are told at every
  /// repetition and when the character has finished and stands again.
  void startExercise(MascotExercise exercise) {
    final run = ++_exerciseRun;
    _exercise = exercise;
    _finishedExercise = null;
    _exerciseCount = 0;
    engine.playExercise(
      exercise,
      onCount: (count) {
        if (_disposed || run != _exerciseRun) return;
        _exerciseCount = count;
        notifyListeners();
      },
      onDone: () {
        if (_disposed || run != _exerciseRun) return;
        _exercise = null;
        _finishedExercise = exercise;
        _exerciseCount = 0;
        notifyListeners();
      },
    );
    notifyListeners();
  }

  /// Stops the exercise; the character stands again. Also forgets the one
  /// it had finished.
  void stopExercise() {
    if (_exercise == null && _finishedExercise == null) return;
    _exerciseRun++;
    final running = _exercise != null;
    _exercise = null;
    _finishedExercise = null;
    _exerciseCount = 0;
    if (running) engine.stopExercise();
    notifyListeners();
  }

  void setFraming(MascotFraming framing) {
    _framing = framing;
    engine.setFraming(framing);
    notifyListeners();
  }

  void setMaxFps(int fps) {
    _maxFps = fps;
    engine.setMaxFps(fps);
    notifyListeners();
  }

  /// Reads the drawing cost from the engine.
  void refreshStats() {
    final stats = engine.readStats();
    if (stats == null) return;
    _stats = stats;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    engine.dispose();
    super.dispose();
  }
}
