import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tutoring/core/theme/app_theme.dart';
import 'package:tutoring/core/theme/app_tokens.dart';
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
  Widget home = const _Screen(),
}) => ProviderScope(
  overrides: [
    ...fakeMascotOverrides(
      engines: engines,
      prefs: prefs,
      failLoading: failLoading,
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
      expect(
        rect.bottom,
        moreOrLessEquals(size.height - MascotCorner.margin),
      );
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
    expect(find.text(MascotLines.stretchNowLabel), findsOneWidget);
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
    await tester.pump(
      MascotCorner.calmDelay - const Duration(milliseconds: 1),
    );
    expect(engine.calls, isEmpty);
    await tester.pump(const Duration(milliseconds: 1));
    expect(engine.calls, ['setMaxFps ${MascotCorner.idleFps}']);
  });

  for (final size in TestScreenSizes.all) {
    testWidgets(
      'talks through a stretch after a quiz at ${size.width.toInt()}',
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

        await tester.tap(find.byKey(MascotBubble.replyKey(MascotReply.accept)));
        await tester.pumpAndSettle();
        expect(find.text(MascotLines.stretching.message), findsOneWidget);
        expect(find.text(MascotLines.doneLabel), findsOneWidget);
        expect(engine.calls.last, 'playGesture cheer');
        expect(tester.takeException(), isNull);

        await tester.tap(find.byKey(MascotBubble.replyKey(MascotReply.done)));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text(MascotLines.praise.message), findsOneWidget);
        expect(engine.calls.last, 'playGesture wave');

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

  testWidgets(
    'lets the character go while another page covers the screen',
    (tester) async {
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
    },
  );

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
