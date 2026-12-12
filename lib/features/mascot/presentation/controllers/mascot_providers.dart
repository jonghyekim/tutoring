import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tutoring/features/mascot/presentation/controllers/mascot_talk_controller.dart';
import 'package:tutoring/features/mascot/presentation/services/mascot_engine.dart';
import 'package:tutoring/features/mascot/presentation/services/mascot_prefs.dart';

/// Creates the engine that draws the character. Tests replace it, because
/// the browser's 3D drawing does not exist in a widget test.
final mascotEngineFactoryProvider = Provider<MascotEngineFactory>(
  (_) => createMascotEngine,
);

/// Whether the character can be drawn here (web, and the iOS and Android
/// apps).
final mascotSupportedProvider = Provider<bool>(
  (ref) => ref.watch(mascotEngineFactoryProvider)().isSupported,
);

/// Clock behind "25분째", the quiet time between invitations and how often
/// the mascot remarks; tests override it so they do not have to wait.
final mascotClockProvider = Provider<DateTime Function()>((_) => DateTime.now);

/// Picks which of several lines the mascot says: given a count it returns a
/// whole number from 0 up to, not including, that count. Random in the app;
/// tests override it so they know the line.
final mascotRollProvider = Provider<int Function(int count)>(
  (_) => math.Random().nextInt,
);

/// Where "그만 보기" and "햄스터 한마디" are remembered.
final mascotPrefsProvider = Provider<MascotPrefs>((_) => createMascotPrefs());

/// When the mascot talks and what its bubble shows. One for the whole app.
final mascotTalkProvider =
    StateNotifierProvider<MascotTalkController, MascotTalkState>(
      (ref) => MascotTalkController(
        clock: ref.watch(mascotClockProvider),
        prefs: ref.watch(mascotPrefsProvider),
        roll: ref.watch(mascotRollProvider),
      ),
    );

/// Whether a screen that hosts the mascot shows it: the platform can draw
/// it and the user has not turned it off. Screens use this to leave room.
final mascotShownProvider = Provider<bool>(
  (ref) =>
      ref.watch(mascotSupportedProvider) &&
      ref.watch(mascotTalkProvider.select((state) => state.enabled)),
);
