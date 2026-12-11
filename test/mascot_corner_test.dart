import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tutoring/core/theme/app_theme.dart';
import 'package:tutoring/core/theme/app_tokens.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_exercise.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_framing.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_speech.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_trigger.dart';
import 'package:tutoring/features/mascot/domain/mascot_lines.dart';
import 'package:tutoring/features/mascot/presentation/controllers/mascot_providers.dart';
import 'package:tutoring/features/mascot/presentation/controllers/mascot_talk_controller.dart';
import 'package:tutoring/features/mascot/presentation/services/mascot_prefs.dart';
import 'package:tutoring/features/mascot/presentation/widgets/mascot_bubble.dart';
import 'package:tutoring/features/mascot/presentation/widgets/mascot_corner.dart';
import 'package:tutoring/features/mascot/presentation/widgets/mascot_safe_body.dart';

import 'helpers/fake_mascot_engine.dart';
import 'helpers/screen_sizes.dart';

const _openPageKey = Key('open-page');
const _openDialogKey = Key('open-dialog');

/// A screen with the mascot in its floating button slot, like the home.
class _Screen extends StatelessWidget {
  const _Screen();

  @override
  Widget build(BuildContext context) => Scaffold(
    floatingActionButton: const MascotCorner(),
    floatingActionButtonLocation: FloatingActionButtonLocation.startFloat,
    body: Column(
      children: [
        TextButton(
          key: _openPageKey,
          onPressed:
              () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder:
                      (_) => const Scaffold(body: Center(child: Text('다른 화면'))),
                ),
              ),
          child: const Text('열기'),
        ),
        TextButton(
          key: _openDialogKey,
          onPressed:
              () => showDialog<void>(
                context: context,
                builder: (_) => const AlertDialog(title: Text('창')),
              ),
          child: const Text('창 열기'),
        ),
      ],
    ),
  );
}

Widget _app({
  List<FakeMascotEngine>? engines,
  MascotPrefs? prefs,
  bool supported = true,
  bool failLoading = false,
  Future<void>? loading,
  Widget home = const _Screen(),
}) => ProviderScope(
  overrides: [
    ...fakeMascotOverrides(
      engines: engines,
      prefs: prefs,
      failLoading: failLoading,
      loading: loading,
    ),
    if (!supported) mascotSupportedProvider.overrideWithValue(false),
  ],
  child: MaterialApp(theme: AppTheme.light, home: home),
);

MascotTalkController _talk(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(MaterialApp)),
).read(mascotTalkProvider.notifier);

Finder get _hamster => find.byKey(MascotCorner.hamsterKey);
Finder get _bubble => find.byType(MascotBubble);

void main() {
  testAtScreenSizes(
    'stands in the bottom left corner',
    () => _app(),
    verify: (tester, size) async {
      final rect = tester.getRect(_hamster);
      final expected =
          size.width < 600 ? const Size(96, 112) : const Size(120, 140);
      expect(rect.width, moreOrLessEquals(expected.width));
      expect(rect.height, moreOrLessEquals(expected.height));
      expect(rect.left, moreOrLessEquals(MascotCorner.margin));
      expect(rect.bottom, moreOrLessEquals(size.height - MascotCorner.margin));
      expect(find.byKey(FakeMascotEngine.viewKey), findsOneWidget);
      expect(_bubble, findsNothing);
    },
  );

  testWidgets('draws the whole body, slowly while it just stands', (
    tester,
  ) async {
    final engines = <FakeMascotEngine>[];
    await tester.pumpAtSize(_app(engines: engines), TestScreenSizes.phone);
    expect(engines, hasLength(1));
    expect(engines.single.framing, MascotFraming.full);
    expect(engines.single.calls, ['setMaxFps ${MascotCorner.idleFps}']);
    expect(MascotCorner.livelyFps, lessThanOrEqualTo(30));
  });

  testWidgets('shows nothing where the character cannot be drawn', (
    tester,
  ) async {
    final engines = <FakeMascotEngine>[];
    await tester.pumpAtSize(
      _app(engines: engines, supported: false),
      TestScreenSizes.phone,
    );
    expect(_hamster, findsNothing);
    expect(engines, isEmpty);

    // And nothing is ever said there.
    _talk(tester).notifyFinished(MascotTrigger.quizFinished);
    await tester.pump();
    expect(_bubble, findsNothing);
  });

  testWidgets('shows nothing after 그만 보기 was chosen earlier', (tester) async {
    final engines = <FakeMascotEngine>[];
    await tester.pumpAtSize(
      _app(engines: engines, prefs: MemoryMascotPrefs(hidden: true)),
      TestScreenSizes.phone,
    );
    expect(_hamster, findsNothing);
    expect(engines, isEmpty);
  });

  testWidgets('shows nothing when the character fails to load', (tester) async {
    final engines = <FakeMascotEngine>[];
    await tester.pumpAtSize(
      _app(engines: engines, failLoading: true),
      TestScreenSizes.phone,
    );
    expect(_hamster, findsNothing);
    expect(engines.single.disposed, isTrue);

    _talk(tester).notifyFinished(MascotTrigger.quizFinished);
    await tester.pump();
    expect(_bubble, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tap makes it wave and say hello', (tester) async {
    final engines = <FakeMascotEngine>[];
    await tester.pumpAtSize(_app(engines: engines), TestScreenSizes.phone);
    final engine = engines.single..calls.clear();

    await tester.tap(_hamster);
    await tester.pumpAndSettle();

    expect(find.text(MascotLines.greeting.message), findsOneWidget);
    expect(find.text(MascotLines.exerciseNowLabel), findsOneWidget);
    expect(find.text('그만 보기'), findsNothing);
    expect(engine.calls, [
      'setMaxFps ${MascotCorner.livelyFps}',
      'resetFace',
      'setExpression happy 1.00',
      'playGesture wave',
    ]);

    // A tap while it talks does nothing more.
    engine.calls.clear();
    await tester.tap(_hamster);
    await tester.pump();
    expect(engine.calls, isEmpty);
  });

  testWidgets('closing the bubble: a nod, a plain face, then slow again', (
    tester,
  ) async {
    final engines = <FakeMascotEngine>[];
    await tester.pumpAtSize(_app(engines: engines), TestScreenSizes.phone);
    await tester.tap(_hamster);
    await tester.pumpAndSettle();
    final engine = engines.single..calls.clear();

    await tester.tap(find.byKey(MascotBubble.closeKey));
    await tester.pump();
    expect(_bubble, findsNothing);
    expect(engine.calls, ['resetFace', 'playGesture nod']);

    engine.calls.clear();
    await tester.pump(MascotCorner.calmDelay - const Duration(milliseconds: 1));
    expect(engine.calls, isEmpty);
    await tester.pump(const Duration(milliseconds: 1));
    expect(engine.calls, ['setMaxFps ${MascotCorner.idleFps}']);
  });

  for (final size in TestScreenSizes.all) {
    testWidgets(
      'talks through an exercise after a quiz at ${size.width.toInt()}',
      (tester) async {
        final engines = <FakeMascotEngine>[];
        await tester.pumpAtSize(_app(engines: engines), size);
        final engine = engines.single..calls.clear();

        _talk(tester).notifyFinished(MascotTrigger.quizFinished);
        await tester.pumpAndSettle();
        expect(find.textContaining('퀴즈 끝! 수고했어.'), findsOneWidget);
        expect(find.text(MascotLines.acceptLabel), findsOneWidget);
        expect(find.text(MascotLines.declineLabel), findsOneWidget);
        expect(find.text('그만 보기'), findsOneWidget);
        expect(engine.calls.last, 'playGesture wave');

        // The bubble stands to the right of the mascot, on the same floor,
        // and stays on the screen.
        final hamster = tester.getRect(_hamster);
        final bubble = tester.getRect(_bubble);
        expect(bubble.left, moreOrLessEquals(hamster.right));
        expect(bubble.bottom, moreOrLessEquals(hamster.bottom));
        expect(
          bubble.right,
          lessThanOrEqualTo(size.width - MascotCorner.margin + 0.01),
        );
        expect(bubble.width, lessThanOrEqualTo(MascotBubble.maxWidth));
        expect(tester.takeException(), isNull);

        // 할래: the mascot grows and shows the first exercise, with a plain
        // face and no gesture on top.
        final type = size.width < 600 ? ScreenType.mobile : ScreenType.tablet;
        expect(tester.getSize(_hamster), MascotCorner.sizeFor(type));
        engine.calls.clear();
        await tester.tap(find.byKey(MascotBubble.replyKey(MascotReply.accept)));
        await tester.pumpAndSettle();
        expect(engine.calls, ['playExercise jumpingJacks', 'resetFace']);
        expect(tester.getSize(_hamster), MascotCorner.exerciseSizeFor(type));
        expect(find.text('팔 벌려 뛰기'), findsOneWidget);
        expect(find.textContaining(MascotLines.followMe), findsOneWidget);
        expect(find.text(MascotLines.doneLabel), findsOneWidget);
        expect(find.text(MascotLines.anotherLabel), findsOneWidget);
        expect(find.text('10번'), findsOneWidget);
        expect(find.text('그만 보기'), findsNothing);

        // The bigger mascot and its bubble still stand side by side on the
        // screen.
        final bigHamster = tester.getRect(_hamster);
        final guide = tester.getRect(_bubble);
        expect(bigHamster.left, moreOrLessEquals(hamster.left));
        expect(bigHamster.bottom, moreOrLessEquals(hamster.bottom));
        expect(guide.left, moreOrLessEquals(bigHamster.right));
        expect(guide.bottom, moreOrLessEquals(bigHamster.bottom));
        expect(
          guide.right,
          lessThanOrEqualTo(size.width - MascotCorner.margin + 0.01),
        );
        expect(guide.top, greaterThan(0));
        expect(tester.takeException(), isNull);

        // The bubble counts along with the character.
        String progress() =>
            tester.widget<Text>(find.byKey(MascotBubble.progressKey)).data!;
        expect(progress(), MascotCorner.readyLabel);
        engine.reportExerciseCount(1);
        await tester.pump();
        expect(progress(), '1 / 10');
        engine.reportExerciseCount(7);
        await tester.pump();
        expect(progress(), '7 / 10');

        // 다른 거: the next exercise, counted from the start.
        engine.calls.clear();
        await tester.tap(
          find.byKey(MascotBubble.replyKey(MascotReply.another)),
        );
        await tester.pumpAndSettle();
        expect(engine.calls, ['playExercise bigStretch']);
        expect(find.text('기지개'), findsOneWidget);
        expect(find.text('팔 벌려 뛰기'), findsNothing);
        expect(find.text('5초씩 2번'), findsOneWidget);
        expect(progress(), MascotCorner.readyLabel);
        expect(tester.getSize(_hamster), MascotCorner.exerciseSizeFor(type));

        // The character finishes: it waits with the count at its end.
        engine.reportExerciseCount(2);
        engine.reportExerciseDone();
        await tester.pump();
        expect(progress(), '2 / 2 ${MascotCorner.finishedLabel}');
        expect(find.text(MascotLines.doneLabel), findsOneWidget);
        expect(tester.takeException(), isNull);

        // 다 했어: praise with a wave, at its usual size again.
        engine.calls.clear();
        await tester.tap(find.byKey(MascotBubble.replyKey(MascotReply.done)));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text(MascotLines.praise.message), findsOneWidget);
        expect(find.byKey(MascotBubble.progressKey), findsNothing);
        expect(engine.calls, [
          'resetFace',
          'setExpression happy 1.00',
          'playGesture wave',
        ]);
        expect(tester.getSize(_hamster), MascotCorner.sizeFor(type));

        await tester.pump(MascotTalkController.praiseTime);
        expect(_bubble, findsNothing);
        expect(_hamster, findsOneWidget);
        expect(tester.takeException(), isNull);

        // Let the mascot calm down before the test ends.
        await tester.pump(MascotCorner.calmDelay);
        expect(engine.calls.last, 'setMaxFps ${MascotCorner.idleFps}');
      },
    );
  }

  testWidgets('다 했어 in the middle of an exercise stops the character', (
    tester,
  ) async {
    final engines = <FakeMascotEngine>[];
    await tester.pumpAtSize(_app(engines: engines), TestScreenSizes.tablet);
    final engine = engines.single;
    await tester.tap(_hamster);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(MascotBubble.replyKey(MascotReply.accept)));
    await tester.pumpAndSettle();
    engine
      ..reportExerciseCount(4)
      ..calls.clear();

    await tester.tap(find.byKey(MascotBubble.replyKey(MascotReply.done)));
    await tester.pump();
    // It stands again first, then waves.
    expect(engine.calls, [
      'stopExercise',
      'resetFace',
      'setExpression happy 1.00',
      'playGesture wave',
    ]);
    await tester.pump(MascotTalkController.praiseTime);
    await tester.pump(MascotCorner.calmDelay);
    expect(tester.takeException(), isNull);
  });

  testWidgets('closing the bubble ends the exercise and shrinks the mascot', (
    tester,
  ) async {
    final engines = <FakeMascotEngine>[];
    await tester.pumpAtSize(_app(engines: engines), TestScreenSizes.desktop);
    final engine = engines.single;
    await tester.tap(_hamster);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(MascotBubble.replyKey(MascotReply.accept)));
    await tester.pumpAndSettle();
    expect(
      tester.getSize(_hamster),
      MascotCorner.exerciseSizeFor(ScreenType.desktop),
    );
    engine.calls.clear();

    await tester.tap(find.byKey(MascotBubble.closeKey));
    await tester.pumpAndSettle();
    expect(_bubble, findsNothing);
    expect(engine.calls, ['stopExercise', 'playGesture nod']);
    expect(tester.getSize(_hamster), MascotCorner.sizeFor(ScreenType.desktop));
    // A tap says hello again.
    await tester.tap(_hamster);
    await tester.pumpAndSettle();
    expect(find.text(MascotLines.greeting.message), findsOneWidget);
    await tester.pump(MascotCorner.calmDelay);
  });

  testWidgets('an exercise accepted while the character loads starts later', (
    tester,
  ) async {
    final engines = <FakeMascotEngine>[];
    final loaded = Completer<void>();
    await tester.pumpAtSize(
      _app(engines: engines, loading: loaded.future),
      TestScreenSizes.phone,
    );
    final engine = engines.single;
    _talk(tester)
      ..tapMascot()
      ..reply(MascotReply.accept);
    await tester.pump();
    expect(find.text('팔 벌려 뛰기'), findsOneWidget);
    expect(engine.calls, isNot(contains('playExercise jumpingJacks')));

    loaded.complete();
    await tester.pumpAndSettle();
    expect(engine.calls, contains('playExercise jumpingJacks'));
    // Nothing of the greeting it missed is played on top.
    expect(engine.calls, isNot(contains('playGesture wave')));
    expect(tester.takeException(), isNull);
  });

  testWidgets('every exercise can be shown beside the mascot on a phone', (
    tester,
  ) async {
    final engines = <FakeMascotEngine>[];
    await tester.pumpAtSize(_app(engines: engines), TestScreenSizes.phone);
    await tester.tap(_hamster);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(MascotBubble.replyKey(MascotReply.accept)));
    await tester.pumpAndSettle();
    final seen = <String>{};
    // With the first of the rest picked each time, 다른 거 goes back and
    // forth between two; the lines test covers the other guides' size.
    for (var step = 0; step < 3; step++) {
      for (final exercise in MascotExercise.values) {
        if (find.text(exercise.label).evaluate().isNotEmpty) {
          seen.add(exercise.label);
        }
      }
      expect(tester.takeException(), isNull);
      final bubble = tester.getRect(_bubble);
      expect(bubble.top, greaterThan(0));
      expect(
        bubble.right,
        lessThanOrEqualTo(
          TestScreenSizes.phone.width - MascotCorner.margin + 0.01,
        ),
      );
      await tester.tap(find.byKey(MascotBubble.replyKey(MascotReply.another)));
      await tester.pumpAndSettle();
    }
    expect(seen, {'팔 벌려 뛰기', '기지개'});
  });

  testWidgets('그만 보기 takes the mascot away and remembers it', (tester) async {
    final engines = <FakeMascotEngine>[];
    final prefs = MemoryMascotPrefs();
    await tester.pumpAtSize(
      _app(engines: engines, prefs: prefs),
      TestScreenSizes.phone,
    );
    _talk(tester).notifyFinished(MascotTrigger.quizFinished);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(MascotBubble.stopKey));
    await tester.pump();
    expect(_hamster, findsNothing);
    expect(_bubble, findsNothing);
    expect(engines.single.disposed, isTrue);
    expect(prefs.hidden, isTrue);

    // Turned on again (the switch in 마이): a new character comes.
    _talk(tester).setEnabled(true);
    await tester.pump();
    await tester.pump();
    expect(_hamster, findsOneWidget);
    expect(engines, hasLength(2));
    expect(engines.last.disposed, isFalse);
  });

  testWidgets('lets the character go while another page covers the screen', (
    tester,
  ) async {
    final engines = <FakeMascotEngine>[];
    await tester.pumpAtSize(_app(engines: engines), TestScreenSizes.phone);
    await tester.tap(_hamster);
    await tester.pumpAndSettle();
    expect(_bubble, findsOneWidget);

    await tester.tap(find.byKey(_openPageKey));
    await tester.pumpAndSettle();
    expect(find.text('다른 화면'), findsOneWidget);
    // Only one character is alive at a time, and this one is not drawn.
    expect(engines.single.disposed, isTrue);
    expect(
      ProviderScope.containerOf(
        tester.element(find.text('다른 화면')),
      ).read(mascotTalkProvider).speech,
      isNull,
    );

    // Nothing is said while no mascot is on screen.
    _talk(tester).notifyFinished(MascotTrigger.quizFinished);
    await tester.pump();
    expect(_bubble, findsNothing);

    // Back on the screen: a new character, and it says what waited.
    Navigator.of(tester.element(find.text('다른 화면'))).pop();
    await tester.pumpAndSettle();
    expect(engines, hasLength(2));
    expect(engines.last.disposed, isFalse);
    expect(_hamster, findsOneWidget);
    expect(find.textContaining('퀴즈 끝!'), findsOneWidget);

    await tester.pump(MascotCorner.calmDelay);
  });

  testWidgets('stays while only a dialog is on top', (tester) async {
    final engines = <FakeMascotEngine>[];
    await tester.pumpAtSize(_app(engines: engines), TestScreenSizes.phone);

    await tester.tap(find.byKey(_openDialogKey));
    await tester.pumpAndSettle();
    expect(find.text('창'), findsOneWidget);
    expect(engines.single.disposed, isFalse);
    expect(_hamster, findsOneWidget);
  });

  testWidgets('is disposed with its screen', (tester) async {
    final engines = <FakeMascotEngine>[];
    await tester.pumpAtSize(_app(engines: engines), TestScreenSizes.phone);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(engines.single.disposed, isTrue);
    expect(tester.takeException(), isNull);
  });

  group('MascotSafeBody', () {
    Widget page({required bool supported, double contentHeight = 300}) => _app(
      supported: supported,
      home: Scaffold(
        floatingActionButton: const MascotCorner(),
        floatingActionButtonLocation: FloatingActionButtonLocation.startFloat,
        body: MascotSafeBody(
          child: Center(
            child: SizedBox(
              key: const Key('content'),
              width: 200,
              height: contentHeight,
            ),
          ),
        ),
      ),
    );

    testAtScreenSizes(
      'centers the content in the space above the mascot',
      () => page(supported: true),
      verify: (tester, size) async {
        final content = tester.getRect(find.byKey(const Key('content')));
        final hamster = tester.getRect(_hamster);
        final free =
            size.height -
            MascotCorner.talkingHeight(AppBreakpoints.of(size.width));
        expect(content.center.dy, moreOrLessEquals(free / 2));
        expect(content.bottom, lessThan(hamster.top));
      },
    );

    testWidgets('scrolls content that does not fit above the mascot', (
      tester,
    ) async {
      await tester.pumpAtSize(
        page(supported: true, contentHeight: 600),
        const Size(375, 667),
      );
      expect(tester.takeException(), isNull);
      final content = find.byKey(const Key('content'));
      expect(tester.getRect(content).top, 0);

      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -400),
      );
      await tester.pump();
      // Scrolled to the end, the content ends above the mascot.
      expect(
        tester.getRect(content).bottom,
        lessThanOrEqualTo(tester.getRect(_hamster).top + 0.01),
      );
    });

    testWidgets('leaves the page alone when there is no mascot', (
      tester,
    ) async {
      await tester.pumpAtSize(page(supported: false), TestScreenSizes.phone);
      expect(find.byType(SingleChildScrollView), findsNothing);
      expect(
        tester.getRect(find.byKey(const Key('content'))).center.dy,
        TestScreenSizes.phone.height / 2,
      );
    });
  });
}
