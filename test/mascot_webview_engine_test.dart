import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_exercise.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_framing.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_gesture.dart';
import 'package:tutoring/features/mascot/presentation/controllers/mascot_controller.dart';
import 'package:tutoring/features/mascot/presentation/services/mascot_engine.dart';
import 'package:tutoring/features/mascot/presentation/services/mascot_engine_webview.dart';
import 'package:tutoring/features/mascot/presentation/widgets/mascot_view.dart';

/// Stands in for the WebView page: remembers what the engine ran in it and
/// lets a test post what the real page would.
class _FakePage implements MascotPage {
  static const viewKey = Key('fake-mascot-page');

  final scripts = <String>[];
  bool opened = false;
  bool closed = false;
  late void Function(String message) _onMessage;
  late void Function(String reason) _onError;

  @override
  void open({
    required void Function(String message) onMessage,
    required void Function(String reason) onError,
  }) {
    opened = true;
    _onMessage = onMessage;
    _onError = onError;
  }

  @override
  void run(String script) => scripts.add(script);

  @override
  Widget buildView(BuildContext context) => const SizedBox(key: viewKey);

  @override
  void close() => closed = true;

  void post(Map<String, Object?> message) => _onMessage(jsonEncode(message));

  void fail(String reason) => _onError(reason);

  void postReady() => post({
    'type': 'ready',
    'expressions': ['happy', 'sad'],
    'morphs': ['jawOpen'],
    'gestures': ['nod', 'wave'],
    'exercises': ['neckTilt'],
  });
}

void main() {
  late _FakePage page;
  late int pagesCreated;

  WebViewMascotEngine newEngine({MascotFraming framing = MascotFraming.full}) {
    pagesCreated = 0;
    return WebViewMascotEngine(
      framing: framing,
      createPage: () {
        pagesCreated++;
        return page = _FakePage();
      },
    );
  }

  /// Shows the engine's view, which is what opens the page.
  Future<void> show(WidgetTester tester, MascotEngine engine) =>
      tester.pumpWidget(MaterialApp(home: Builder(builder: engine.buildView)));

  /// Shows the view and has the page go through loading.
  Future<void> stand(WidgetTester tester, MascotEngine engine) async {
    await show(tester, engine);
    page
      ..post({'type': 'loaded'})
      ..postReady();
    page.scripts.clear();
  }

  testWidgets('opens no page until its view is shown', (tester) async {
    final engine = newEngine();
    expect(engine.isSupported, isTrue);
    expect(pagesCreated, 0);

    await show(tester, engine);
    expect(pagesCreated, 1);
    expect(page.opened, isTrue);
    expect(find.byKey(_FakePage.viewKey), findsOneWidget);

    // Building again keeps the same page.
    await show(tester, engine);
    expect(pagesCreated, 1);
  });

  testWidgets('lets touches through to the widgets under it', (tester) async {
    final engine = newEngine();
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => taps++,
            ),
            Builder(builder: engine.buildView),
          ],
        ),
      ),
    );

    await tester.tapAt(const Offset(100, 100));
    expect(taps, 1);
  });

  testWidgets('mounts the character once the script is there, with the '
      'framing and speed asked for', (tester) async {
    final engine = newEngine(framing: MascotFraming.full)..setMaxFps(15);
    await show(tester, engine);
    expect(page.scripts, isEmpty);

    page.post({'type': 'loaded'});

    expect(page.scripts, [
      'mascotBridge.mount({"framing":"full","maxFps":15})',
    ]);
  });

  testWidgets('is ready with what the page says the character offers', (
    tester,
  ) async {
    final engine = newEngine();
    await show(tester, engine);
    page
      ..post({'type': 'loaded'})
      ..postReady();

    final capabilities = await engine.ready;

    expect(capabilities.expressions, ['happy', 'sad']);
    expect(capabilities.morphs, ['jawOpen']);
    expect(capabilities.gestures, ['nod', 'wave']);
    expect(capabilities.exercises, ['neckTilt']);
  });

  testWidgets('catches up on what changed while the character was mounted', (
    tester,
  ) async {
    final engine = newEngine(framing: MascotFraming.full)..setMaxFps(15);
    await show(tester, engine);
    page.post({'type': 'loaded'});
    page.scripts.clear();

    engine
      ..setMaxFps(30)
      ..setFraming(MascotFraming.face);
    expect(page.scripts, isEmpty);
    page.postReady();

    expect(page.scripts, [
      'mascotBridge.call("setFraming", ["face"])',
      'mascotBridge.call("setMaxFps", [30])',
    ]);
  });

  testWidgets('fails when the page says so', (tester) async {
    final engine = newEngine();
    await show(tester, engine);
    page
      ..post({'type': 'loaded'})
      ..post({'type': 'failed', 'message': 'no WebGL'});

    await expectLater(
      engine.ready,
      throwsA(
        isA<MascotLoadException>().having(
          (error) => error.message,
          'message',
          'no WebGL',
        ),
      ),
    );
  });

  testWidgets('fails when the page cannot be opened', (tester) async {
    final engine = newEngine();
    final controller = MascotController(engine);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(home: MascotView(controller: controller)),
    );
    final started = controller.start();

    page.fail('file not found');
    await started;

    expect(controller.status, MascotStatus.failed);
  });

  testWidgets('does nothing in the page until the character stands', (
    tester,
  ) async {
    final engine = newEngine();
    await show(tester, engine);

    engine
      ..setExpression('happy', 1)
      ..playGesture(MascotGesture.wave)
      ..playExercise(MascotExercise.neckTilt)
      ..stopExercise();
    expect(engine.readStats(), isNull);

    expect(page.scripts, isEmpty);
  });

  testWidgets('passes every call on to the character', (tester) async {
    final engine = newEngine();
    await stand(tester, engine);

    engine
      ..setExpression('happy', 0.5)
      ..setMorph('jawOpen', 1)
      ..resetFace()
      ..setLook(-1, 0.25)
      ..releaseLook()
      ..playGesture(MascotGesture.wave)
      ..setFraming(MascotFraming.bust)
      ..setMaxFps(30);

    expect(page.scripts, [
      'mascotBridge.call("setExpression", ["happy",0.5])',
      'mascotBridge.call("setMorph", ["jawOpen",1.0])',
      'mascotBridge.call("resetFace", [])',
      'mascotBridge.call("setLook", [-1.0,0.25])',
      'mascotBridge.call("releaseLook", [])',
      'mascotBridge.call("playGesture", ["wave"])',
      'mascotBridge.call("setFraming", ["bust"])',
      'mascotBridge.call("setMaxFps", [30])',
    ]);
  });

  testWidgets('reports the repetitions of an exercise and its end', (
    tester,
  ) async {
    final engine = newEngine();
    await stand(tester, engine);
    final counts = <int>[];
    var done = 0;

    engine.playExercise(
      MascotExercise.neckTilt,
      onCount: counts.add,
      onDone: () => done++,
    );
    expect(page.scripts, ['mascotBridge.playExercise("neckTilt", 1)']);

    page
      ..post({'type': 'count', 'run': 1, 'count': 1})
      ..post({'type': 'count', 'run': 1, 'count': 2})
      ..post({'type': 'done', 'run': 1});

    expect(counts, [1, 2]);
    expect(done, 1);
  });

  testWidgets('drops the news of an exercise that was stopped or replaced', (
    tester,
  ) async {
    final engine = newEngine();
    await stand(tester, engine);
    final first = <int>[];
    final second = <int>[];
    var done = 0;

    engine.playExercise(
      MascotExercise.neckTilt,
      onCount: first.add,
      onDone: () => done++,
    );
    engine.playExercise(
      MascotExercise.shrug,
      onCount: second.add,
      onDone: () => done++,
    );
    // The first exercise's news arrives late.
    page
      ..post({'type': 'count', 'run': 1, 'count': 3})
      ..post({'type': 'done', 'run': 1})
      ..post({'type': 'count', 'run': 2, 'count': 1});
    expect(first, isEmpty);
    expect(second, [1]);
    expect(done, 0);

    engine.stopExercise();
    page
      ..post({'type': 'count', 'run': 2, 'count': 2})
      ..post({'type': 'done', 'run': 2});
    expect(second, [1]);
    expect(done, 0);
    expect(page.scripts.last, 'mascotBridge.call("stopExercise", [])');
  });

  testWidgets('reads the numbers the page sent last and asks for new ones', (
    tester,
  ) async {
    final engine = newEngine();
    await stand(tester, engine);

    expect(engine.readStats(), isNull);
    expect(page.scripts, ['mascotBridge.stats()']);

    page.post({
      'type': 'stats',
      'stats': {
        'fps': 29,
        'cpuMs': 0.5,
        'triangles': 23572,
        'drawCalls': 23,
        'jsHeapMb': -1,
        'loadMs': 180.4,
        'bufferWidth': 192,
        'bufferHeight': 224,
      },
    });
    final stats = engine.readStats()!;

    expect(stats.fps, 29);
    expect(stats.cpuMsPerFrame, 0.5);
    expect(stats.triangles, 23572);
    expect(stats.drawCalls, 23);
    // Safari's engine does not report memory.
    expect(stats.jsHeapMb, isNull);
    expect(stats.loadMs, 180.4);
    expect(stats.bufferWidth, 192);
    expect(stats.bufferHeight, 224);
  });

  testWidgets('mounts the character again when the page was loaded again', (
    tester,
  ) async {
    final engine = newEngine(framing: MascotFraming.full)..setMaxFps(15);
    await stand(tester, engine);
    engine.setMaxFps(30);
    page.scripts.clear();

    // What the page posts after iOS stopped it and it was reloaded.
    page.post({'type': 'loaded'});
    expect(page.scripts, [
      'mascotBridge.mount({"framing":"full","maxFps":30})',
    ]);

    // Nothing is run in the page while the new character is not there yet.
    engine.playGesture(MascotGesture.wave);
    expect(page.scripts, hasLength(1));

    page.postReady();
    engine.playGesture(MascotGesture.wave);
    expect(page.scripts.last, 'mascotBridge.call("playGesture", ["wave"])');
  });

  testWidgets('ignores what it cannot read', (tester) async {
    final engine = newEngine();
    await stand(tester, engine);

    page
      .._onMessage('not json')
      .._onMessage('[1, 2]')
      ..post({'type': 'somethingNew'})
      ..post({'type': 'count', 'run': 'x', 'count': 'y'});

    expect(page.scripts, isEmpty);
  });

  testWidgets('lets the page go and stays quiet after dispose', (tester) async {
    final engine = newEngine();
    await stand(tester, engine);
    var counted = 0;
    engine.playExercise(MascotExercise.neckTilt, onCount: (_) => counted++);
    page.scripts.clear();

    engine.dispose();
    expect(page.closed, isTrue);

    page.post({'type': 'count', 'run': 1, 'count': 1});
    engine.setMaxFps(30);
    expect(counted, 0);
    expect(page.scripts, isEmpty);
  });

  testWidgets('a controller drives it like any other engine', (tester) async {
    final engine = newEngine();
    final controller = MascotController(engine, framing: MascotFraming.full);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(home: MascotView(controller: controller, compact: true)),
    );
    final started = controller.start();
    page
      ..post({'type': 'loaded'})
      ..postReady();
    await started;
    expect(controller.isReady, isTrue);

    controller.startExercise(MascotExercise.neckTilt);
    page.post({'type': 'count', 'run': 1, 'count': 2});
    expect(controller.exerciseCount, 2);

    page.post({'type': 'done', 'run': 1});
    expect(controller.exercise, isNull);
    expect(controller.finishedExercise, MascotExercise.neckTilt);
  });
}
