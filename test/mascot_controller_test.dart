import 'package:flutter_test/flutter_test.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_exercise.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_expression.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_framing.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_gesture.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_mood.dart';
import 'package:tutoring/features/mascot/presentation/controllers/mascot_controller.dart';
import 'package:tutoring/features/mascot/presentation/services/mascot_engine.dart';
import 'package:tutoring/features/mascot/presentation/services/mascot_engine_stub.dart';

import 'helpers/fake_mascot_engine.dart';

void main() {
  test('becomes ready and lists what the character offers', () async {
    final engine = FakeMascotEngine();
    final controller = MascotController(engine);
    addTearDown(controller.dispose);
    expect(controller.status, MascotStatus.loading);

    var notified = 0;
    controller.addListener(() => notified++);
    await controller.start();

    expect(controller.status, MascotStatus.ready);
    expect(notified, 1);
    expect(controller.expressions, MascotExpression.values);
    expect(controller.gestures, MascotGesture.values);
    expect(controller.exercises, MascotExercise.values);
    expect(controller.morphs, sampleMascotCapabilities.morphs);
  });

  test('offers only the expressions the character has', () async {
    final controller = MascotController(
      FakeMascotEngine(
        capabilities: const MascotCapabilities(
          // Out of the enum's order, with a name the app does not know.
          expressions: ['blink', 'somethingCustom', 'happy'],
          gestures: ['wave'],
        ),
      ),
    );
    addTearDown(controller.dispose);
    await controller.start();

    expect(controller.expressions, [
      MascotExpression.happy,
      MascotExpression.blink,
    ]);
    expect(controller.gestures, [MascotGesture.wave]);
  });

  test('a mood resets the face and sets its expressions', () async {
    final engine = FakeMascotEngine();
    final controller = MascotController(engine);
    addTearDown(controller.dispose);
    await controller.start();
    controller.setMorph('browDownLeft', 0.8);
    engine.calls.clear();

    controller.applyMood(MascotMood.yawn);

    expect(engine.calls, [
      'resetFace',
      'setExpression aa 1.00',
      'setExpression blink 1.00',
    ]);
    expect(controller.mood, MascotMood.yawn);
    expect(controller.expressionValue(MascotExpression.aa), 1);
    expect(controller.expressionValue(MascotExpression.happy), 0);
    expect(controller.morphValue('browDownLeft'), 0);
  });

  test('moving a control by hand leaves no mood selected', () async {
    final engine = FakeMascotEngine();
    final controller = MascotController(engine);
    addTearDown(controller.dispose);
    await controller.start();
    controller.applyMood(MascotMood.happy);

    controller.setExpression(MascotExpression.surprised, 0.4);

    expect(controller.mood, isNull);
    expect(controller.expressionValue(MascotExpression.surprised), 0.4);
    // The mood's own value stays until something changes it.
    expect(controller.expressionValue(MascotExpression.happy), 1);
    expect(engine.calls.last, 'setExpression surprised 0.40');

    controller.applyMood(MascotMood.neutral);
    controller.setMorph('jawOpen', 1);
    expect(controller.mood, isNull);
    expect(controller.morphValue('jawOpen'), 1);
    expect(engine.calls.last, 'setMorph jawOpen 1.00');
  });

  test('gestures, framing and the frame limit go to the engine', () async {
    final engine = FakeMascotEngine();
    final controller = MascotController(engine, framing: MascotFraming.full);
    addTearDown(controller.dispose);
    await controller.start();
    expect(controller.framing, MascotFraming.full);
    expect(controller.maxFps, 60);

    controller.play(MascotGesture.cheer);
    controller.setFraming(MascotFraming.face);
    controller.setMaxFps(30);

    expect(engine.calls, [
      'playGesture cheer',
      'setFraming face',
      'setMaxFps 30',
    ]);
    expect(controller.framing, MascotFraming.face);
    expect(controller.maxFps, 30);
  });

  test(
    'an exercise is counted and ends when the character has done it',
    () async {
      final engine = FakeMascotEngine();
      final controller = MascotController(engine);
      addTearDown(controller.dispose);
      await controller.start();
      expect(controller.exercise, isNull);

      var notified = 0;
      controller.addListener(() => notified++);
      controller.startExercise(MascotExercise.jumpingJacks);
      expect(engine.calls, ['playExercise jumpingJacks']);
      expect(controller.exercise, MascotExercise.jumpingJacks);
      expect(controller.exerciseCount, 0);
      expect(notified, 1);

      engine.reportExerciseCount(1);
      engine.reportExerciseCount(2);
      expect(controller.exerciseCount, 2);
      expect(notified, 3);

      expect(controller.finishedExercise, isNull);
      engine.reportExerciseDone();
      expect(controller.exercise, isNull);
      expect(controller.finishedExercise, MascotExercise.jumpingJacks);
      expect(controller.exerciseCount, 0);
      expect(notified, 4);

      // A new one, or a stop, forgets the finished one.
      controller.startExercise(MascotExercise.shrug);
      expect(controller.finishedExercise, isNull);
      engine.reportExerciseDone();
      expect(controller.finishedExercise, MascotExercise.shrug);
      engine.calls.clear();
      controller.stopExercise();
      expect(controller.finishedExercise, isNull);
      // The character already stands: nothing to tell it.
      expect(engine.calls, isEmpty);
    },
  );

  test('a stopped exercise is over at once', () async {
    final engine = FakeMascotEngine();
    final controller = MascotController(engine);
    addTearDown(controller.dispose);
    await controller.start();

    // Nothing to stop yet.
    controller.stopExercise();
    expect(engine.calls, isEmpty);

    controller.startExercise(MascotExercise.shrug);
    engine.reportExerciseCount(3);
    controller.stopExercise();
    expect(engine.calls, ['playExercise shrug', 'stopExercise']);
    expect(controller.exercise, isNull);
    expect(controller.exerciseCount, 0);
  });

  test('what an earlier exercise still reports is ignored', () async {
    final controller = MascotController(_LateEngine());
    addTearDown(controller.dispose);
    await controller.start();
    final engine = controller.engine as _LateEngine;

    controller.startExercise(MascotExercise.twist);
    controller.startExercise(MascotExercise.neckTilt);
    expect(controller.exercise, MascotExercise.neckTilt);

    // The first exercise reports after the second one has started.
    engine.counts.first(3);
    engine.dones.first();
    expect(controller.exercise, MascotExercise.neckTilt);
    expect(controller.exerciseCount, 0);

    engine.counts.last(1);
    expect(controller.exerciseCount, 1);
  });

  test('stats arrive when asked for', () async {
    final controller = MascotController(FakeMascotEngine());
    addTearDown(controller.dispose);
    await controller.start();
    expect(controller.stats, isNull);

    controller.refreshStats();

    expect(controller.stats, same(sampleMascotStats));
  });

  test('a failed load is reported, not thrown', () async {
    final controller = MascotController(FakeMascotEngine(failLoading: true));
    addTearDown(controller.dispose);

    await controller.start();

    expect(controller.status, MascotStatus.failed);
    expect(controller.isReady, isFalse);
  });

  test('on a computer the character is unsupported from the start', () async {
    // This is the engine the tests and the desktop apps really get.
    final controller = MascotController(createMascotEngine());
    addTearDown(controller.dispose);
    expect(controller.engine, isA<UnsupportedMascotEngine>());
    expect(controller.status, MascotStatus.unsupported);

    await controller.start();

    expect(controller.status, MascotStatus.unsupported);
    expect(controller.expressions, isEmpty);
  });

  test('disposing the controller disposes the engine', () {
    final engine = FakeMascotEngine();
    MascotController(engine).dispose();
    expect(engine.disposed, isTrue);
  });
}

/// Keeps what every exercise was given to report with, so a test can let an
/// earlier one report late.
class _LateEngine extends FakeMascotEngine {
  final counts = <void Function(int count)>[];
  final dones = <void Function()>[];

  @override
  void playExercise(
    MascotExercise exercise, {
    void Function(int count)? onCount,
    void Function()? onDone,
  }) {
    counts.add(onCount!);
    dones.add(onDone!);
  }
}
