import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_framing.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_gesture.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_stats.dart';
import 'package:tutoring/features/mascot/presentation/controllers/mascot_providers.dart';
import 'package:tutoring/features/mascot/presentation/services/mascot_engine.dart';
import 'package:tutoring/features/mascot/presentation/services/mascot_prefs.dart';

/// What the hamster reports: every expression, and a few of its 36 fine
/// controls.
const sampleMascotCapabilities = MascotCapabilities(
  expressions: [
    'happy',
    'angry',
    'sad',
    'relaxed',
    'surprised',
    'aa',
    'ih',
    'ou',
    'ee',
    'oh',
    'blink',
    'blinkLeft',
    'blinkRight',
  ],
  morphs: [
    'browDownLeft',
    'browInnerUp',
    'eyeBlinkLeft',
    'cheekPuffLeft',
    'jawOpen',
    'mouthPucker',
  ],
  gestures: ['nod', 'shake', 'wave', 'cheer'],
);

const sampleMascotStats = MascotStats(
  fps: 59.6,
  cpuMsPerFrame: 1.24,
  triangles: 19052,
  drawCalls: 23,
  jsHeapMb: 48.4,
  loadMs: 64,
  bufferWidth: 880,
  bufferHeight: 1100,
);

/// Stands in for the browser character: shows a plain box and writes every
/// call into [calls], for example `setExpression happy 1.00`.
class FakeMascotEngine implements MascotEngine {
  FakeMascotEngine({
    this.isSupported = true,
    this.capabilities = sampleMascotCapabilities,
    this.failLoading = false,
    this.stats = sampleMascotStats,
    this.framing,
  });

  static const viewKey = Key('fake-mascot-view');

  @override
  final bool isSupported;
  final MascotCapabilities capabilities;
  final bool failLoading;
  final MascotStats? stats;

  /// The framing the character was created with, when a test passes it on.
  final MascotFraming? framing;

  final calls = <String>[];
  bool disposed = false;

  @override
  Future<MascotCapabilities> get ready async {
    if (failLoading) throw const MascotLoadException('test failure');
    return capabilities;
  }

  @override
  Widget buildView(BuildContext context) =>
      const ColoredBox(key: viewKey, color: Color(0xFFDDE8D6));

  @override
  void setExpression(String key, double value) =>
      calls.add('setExpression $key ${value.toStringAsFixed(2)}');

  @override
  void setMorph(String name, double value) =>
      calls.add('setMorph $name ${value.toStringAsFixed(2)}');

  @override
  void resetFace() => calls.add('resetFace');

  @override
  void setLook(double x, double y) => calls.add('setLook $x $y');

  @override
  void releaseLook() => calls.add('releaseLook');

  @override
  void playGesture(MascotGesture gesture) =>
      calls.add('playGesture ${gesture.key}');

  @override
  void setFraming(MascotFraming framing) =>
      calls.add('setFraming ${framing.key}');

  @override
  void setMaxFps(int fps) => calls.add('setMaxFps $fps');

  @override
  MascotStats? readStats() => stats;

  @override
  void dispose() => disposed = true;
}

/// Overrides that make the mascot show in a widget test, as it does on web.
///
/// Every character the app creates is a new [FakeMascotEngine], added to
/// [engines] in order. "그만 보기" is kept in [prefs] (in memory), and
/// [clock] replaces the mascot's clock.
///
/// The mascot makes no remarks unless [chatty] is true, so that a test of
/// something else is not met by a welcome; in the app they are on. With
/// them on it always says the first line it may, unless [roll] picks.
/// [chatty] is not used when [prefs] is given.
List<Override> fakeMascotOverrides({
  List<FakeMascotEngine>? engines,
  MascotPrefs? prefs,
  DateTime Function()? clock,
  bool failLoading = false,
  bool chatty = false,
  int Function(int count)? roll,
}) => [
  mascotSupportedProvider.overrideWithValue(true),
  mascotEngineFactoryProvider.overrideWithValue(({
    MascotFraming framing = MascotFraming.bust,
  }) {
    final engine = FakeMascotEngine(framing: framing, failLoading: failLoading);
    engines?.add(engine);
    return engine;
  }),
  mascotPrefsProvider.overrideWithValue(
    prefs ?? MemoryMascotPrefs(chatty: chatty),
  ),
  mascotRollProvider.overrideWithValue(roll ?? (_) => 0),
  if (clock != null) mascotClockProvider.overrideWithValue(clock),
];
