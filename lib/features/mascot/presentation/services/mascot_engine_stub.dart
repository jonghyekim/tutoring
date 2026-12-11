import 'package:flutter/widgets.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_exercise.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_framing.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_gesture.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_stats.dart';
import 'package:tutoring/features/mascot/presentation/services/mascot_engine.dart';

MascotEngine createPlatformMascotEngine({required MascotFraming framing}) =>
    const UnsupportedMascotEngine();

/// Engine for platforms without the web character (mobile and desktop
/// apps, and tests). Shows nothing and ignores every call.
class UnsupportedMascotEngine implements MascotEngine {
  const UnsupportedMascotEngine();

  @override
  bool get isSupported => false;

  @override
  Future<MascotCapabilities> get ready async => const MascotCapabilities();

  @override
  Widget buildView(BuildContext context) => const SizedBox.shrink();

  @override
  void setExpression(String key, double value) {}

  @override
  void setMorph(String name, double value) {}

  @override
  void resetFace() {}

  @override
  void setLook(double x, double y) {}

  @override
  void releaseLook() {}

  @override
  void playGesture(MascotGesture gesture) {}

  @override
  void playExercise(
    MascotExercise exercise, {
    void Function(int count)? onCount,
    void Function()? onDone,
  }) {}

  @override
  void stopExercise() {}

  @override
  void setFraming(MascotFraming framing) {}

  @override
  void setMaxFps(int fps) {}

  @override
  MascotStats? readStats() => null;

  @override
  void dispose() {}
}
