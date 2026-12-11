import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tutoring/core/theme/app_theme.dart';
import 'package:tutoring/core/widgets/app_responsive_scaffold.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_framing.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_moment.dart';
import 'package:tutoring/features/mascot/domain/mascot_lines.dart';
import 'package:tutoring/features/mascot/presentation/controllers/mascot_providers.dart';
import 'package:tutoring/features/mascot/presentation/controllers/mascot_talk_controller.dart';
import 'package:tutoring/features/mascot/presentation/services/mascot_prefs.dart';
import 'package:tutoring/features/mascot/presentation/widgets/mascot_bubble.dart';
import 'package:tutoring/features/mascot/presentation/widgets/mascot_corner.dart';

import 'helpers/fake_mascot_engine.dart';
import 'helpers/screen_sizes.dart';

const _barKey = Key('bottom-bar-button');
const _openPageKey = Key('open-page');
const _startKey = Key('start-quiz');

/// A screen for working, like the quiz: a pinned button at the bottom and
/// the mascot only coming out for a remark.
class _WorkScreen extends StatelessWidget {
  const _WorkScreen({this.lift = 0});

  final double lift;

  @override
  Widget build(BuildContext context) => AppResponsiveScaffold(
    title: const Text('퀴즈'),
    corner: MascotCorner.peek(moment: MascotMoment.quizStart, lift: lift),
    bottomBar: FilledButton(
      key: _barKey,
      onPressed: () {},
      child: const Text('정답 확인'),
    ),
    body: ListView(
      children: [
        TextButton(
          key: _openPageKey,
          onPressed:
              () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder:
                      (_) => const Scaffold(body: Center(child: Text('관련 노트'))),
                ),
              ),
          child: const Text('관련 노트 보기'),
        ),
      ],
    ),
  );
}

/// A screen where the mascot stands, like home, that opens the work screen.
class _HomeScreen extends StatelessWidget {
  const _HomeScreen();

  @override
  Widget build(BuildContext context) => Scaffold(
    floatingActionButton: const MascotCorner(
      home: true,
      audience: MascotAudience.student,
    ),
    floatingActionButtonLocation: FloatingActionButtonLocation.startFloat,
    body: Center(
      child: TextButton(
        key: _startKey,
        onPressed:
            () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const _WorkScreen()),
            ),
        child: const Text('퀴즈 시작'),
      ),
    ),
  );
}

Widget _app({
  List<FakeMascotEngine>? engines,
  MascotPrefs? prefs,
  bool chatty = true,
  bool supported = true,
  DateTime Function()? clock,
  List<Override> more = const [],
  Widget home = const _WorkScreen(),
}) => ProviderScope(
  overrides: [
    ...fakeMascotOverrides(
      engines: engines,
      prefs: prefs,
      chatty: chatty,
      clock: clock,
    ),
    if (!supported) mascotSupportedProvider.overrideWithValue(false),
    ...more,
  ],
  child: MaterialApp(theme: AppTheme.light, home: home),
);

MascotTalkState _talkState(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(MaterialApp)),
).read(mascotTalkProvider);

Finder get _hamster => find.byKey(MascotCorner.hamsterKey);
Finder get _bubble => find.byType(MascotBubble);
final _line = MascotLines.quizStart.first.message;

/// Shows [app] at [size]. Not `pumpAtSize`: that one lets real time pass,
/// and a remark that opens meanwhile would close on a real timer, which
/// `tester.pump` cannot move.
Future<void> _show(WidgetTester tester, Widget app, Size size) async {
  tester.setScreenSize(size);
  await tester.pumpWidget(app);
  // The corner reports itself, the remark opens, the character loads.
  for (var frame = 0; frame < 3; frame++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

/// Lets the mascot slip away after its bubble closed.
Future<void> _letLeave(WidgetTester tester) async {
  await tester.pump(MascotCorner.leaveDelay);
  await tester.pump(MascotCorner.slideTime);
  await tester.pump();
}

void main() {
  for (final size in TestScreenSizes.all) {
    testWidgets('comes out with its remark, above the bottom bar · '
        '${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      await _show(tester, _app(), size);
      expect(tester.takeException(), isNull);
      expect(find.text(_line), findsOneWidget);
      expect(find.byKey(MascotBubble.remarkKey), findsOneWidget);
      // A remark has nothing to press.
      expect(find.byKey(MascotBubble.closeKey), findsNothing);
      expect(find.text('그만 보기'), findsNothing);

      final hamster = tester.getRect(_hamster);
      final bubble = tester.getRect(_bubble);
      final bar = tester.getRect(find.byKey(_barKey));
      final expected =
          size.width < 600 ? const Size(96, 112) : const Size(120, 140);
      expect(hamster.size, expected);
      expect(hamster.left, moreOrLessEquals(MascotCorner.margin));
      expect(hamster.bottom, lessThan(bar.top));
      expect(bubble.bottom, lessThan(bar.top));
      expect(bubble.left, greaterThanOrEqualTo(hamster.right));
      expect(bubble.right, lessThanOrEqualTo(size.width - MascotCorner.margin));

      await tester.pump(MascotTalkController.remarkTime);
      await _letLeave(tester);
      expect(_hamster, findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('is drawn only while it is out, at 30 pictures a second', (
    tester,
  ) async {
    final engines = <FakeMascotEngine>[];
    await _show(tester, _app(engines: engines), TestScreenSizes.phone);
    expect(engines, hasLength(1));
    expect(engines.single.framing, MascotFraming.full);
    expect(engines.single.calls, contains('setMaxFps 30'));
    expect(engines.single.calls, isNot(contains('setMaxFps 15')));
    expect(engines.single.calls, contains('playGesture cheer'));

    // The remark closes itself; the mascot stays a moment, then slips away.
    await tester.pump(MascotTalkController.remarkTime);
    expect(_bubble, findsNothing);
    expect(_hamster, findsOneWidget);
    expect(engines.single.disposed, isFalse);

    await _letLeave(tester);
    expect(_hamster, findsNothing);
    expect(engines.single.disposed, isTrue);

    // And it does not come back while the learner works.
    await tester.pump(const Duration(minutes: 5));
    expect(engines, hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tap on the remark closes it', (tester) async {
    await _show(tester, _app(), TestScreenSizes.phone);
    await tester.tap(find.byKey(MascotBubble.remarkKey));
    await tester.pump();
    expect(_bubble, findsNothing);
    await _letLeave(tester);
    expect(_hamster, findsNothing);
  });

  testWidgets('so does a tap on the mascot, which says nothing more', (
    tester,
  ) async {
    await _show(tester, _app(), TestScreenSizes.phone);
    await tester.tap(_hamster);
    await tester.pump();
    expect(_bubble, findsNothing);

    // Still there for a moment: a tap now does not start a conversation.
    await tester.tap(_hamster);
    await tester.pump();
    expect(_bubble, findsNothing);
    await _letLeave(tester);
  });

  testWidgets('lift raises it above something else in the corner', (
    tester,
  ) async {
    await _show(tester, _app(), TestScreenSizes.phone);
    final plain = tester.getRect(_hamster);
    await tester.pumpWidget(const SizedBox());

    await _show(
      tester,
      _app(home: const _WorkScreen(lift: 64)),
      TestScreenSizes.phone,
    );
    final lifted = tester.getRect(_hamster);
    expect(lifted.bottom, moreOrLessEquals(plain.bottom - 64));
    expect(lifted.left, plain.left);
    expect(tester.getRect(_bubble).bottom, lessThanOrEqualTo(lifted.bottom));
  });

  testWidgets('nothing comes out with remarks off', (tester) async {
    final engines = <FakeMascotEngine>[];
    await _show(
      tester,
      _app(engines: engines, chatty: false),
      TestScreenSizes.phone,
    );
    expect(engines, isEmpty);
    expect(_hamster, findsNothing);
    expect(_bubble, findsNothing);
  });

  testWidgets('nor after 그만 보기', (tester) async {
    final engines = <FakeMascotEngine>[];
    await _show(
      tester,
      _app(engines: engines, prefs: MemoryMascotPrefs(hidden: true)),
      TestScreenSizes.phone,
    );
    expect(engines, isEmpty);
    expect(_talkState(tester).speech, isNull);
  });

  testWidgets('nor where the character cannot be drawn', (tester) async {
    final engines = <FakeMascotEngine>[];
    await _show(
      tester,
      _app(engines: engines, supported: false),
      TestScreenSizes.phone,
    );
    expect(engines, isEmpty);
    expect(_talkState(tester).speech, isNull);
  });

  testWidgets('a character that fails to load takes its remark along', (
    tester,
  ) async {
    await _show(
      tester,
      ProviderScope(
        overrides: fakeMascotOverrides(chatty: true, failLoading: true),
        child: MaterialApp(theme: AppTheme.light, home: const _WorkScreen()),
      ),
      TestScreenSizes.phone,
    );
    // At once, not when the remark's five seconds are over.
    expect(_hamster, findsNothing);
    expect(_bubble, findsNothing);
    expect(_talkState(tester).speech, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('coming back to the screen is not a new start', (tester) async {
    var now = DateTime(2026, 12, 7, 14);
    final engines = <FakeMascotEngine>[];
    await _show(
      tester,
      _app(engines: engines, clock: () => now),
      TestScreenSizes.phone,
    );
    await tester.pump(MascotTalkController.remarkTime);
    await _letLeave(tester);
    expect(engines, hasLength(1));

    now = now.add(const Duration(minutes: 5));
    await tester.tap(find.byKey(_openPageKey));
    await tester.pumpAndSettle();
    expect(find.text('관련 노트'), findsOneWidget);

    Navigator.of(tester.element(find.text('관련 노트'))).pop();
    await tester.pumpAndSettle();
    expect(find.byKey(_barKey), findsOneWidget);
    expect(engines, hasLength(1));
    expect(_bubble, findsNothing);
  });

  testWidgets('covering the screen sends it away at once', (tester) async {
    final engines = <FakeMascotEngine>[];
    await _show(tester, _app(engines: engines), TestScreenSizes.phone);
    expect(_hamster, findsOneWidget);

    await tester.tap(find.byKey(_openPageKey));
    await tester.pumpAndSettle();
    expect(engines.single.disposed, isTrue);
    expect(_talkState(tester).speech, isNull);
  });

  testWidgets('from a screen where the mascot stands: one character at a '
      'time', (tester) async {
    var now = DateTime(2026, 12, 7, 14);
    final engines = <FakeMascotEngine>[];
    final aliveWhenCreated = <int>[];
    await _show(
      tester,
      _app(
        home: const _HomeScreen(),
        clock: () => now,
        more: [
          mascotEngineFactoryProvider.overrideWithValue(({
            MascotFraming framing = MascotFraming.bust,
          }) {
            aliveWhenCreated.add(
              engines.where((engine) => !engine.disposed).length,
            );
            final engine = FakeMascotEngine(framing: framing);
            engines.add(engine);
            return engine;
          }),
        ],
      ),
      TestScreenSizes.tablet,
    );
    // Home's mascot says its welcome.
    expect(find.text(MascotLines.welcome.first.message), findsOneWidget);
    await tester.pump(MascotTalkController.remarkTime);
    expect(_bubble, findsNothing);

    now = now.add(const Duration(seconds: 30));
    await tester.tap(find.byKey(_startKey));
    await tester.pumpAndSettle();

    // Home's character was let go before the quiz's one came out.
    expect(engines, hasLength(2));
    expect(aliveWhenCreated, [0, 0]);
    expect(engines.first.disposed, isTrue);
    expect(find.text(_line), findsOneWidget);
    expect(_hamster, findsOneWidget);

    await tester.pump(MascotTalkController.remarkTime);
    await _letLeave(tester);
    expect(engines.last.disposed, isTrue);
  });
}
