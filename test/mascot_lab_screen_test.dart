import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tutoring/core/router/app_router.dart';
import 'package:tutoring/core/router/app_routes.dart';
import 'package:tutoring/core/theme/app_theme.dart';
import 'package:tutoring/features/auth/presentation/controllers/auth_providers.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_exercise.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_expression.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_framing.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_gesture.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_mood.dart';
import 'package:tutoring/features/mascot/presentation/controllers/mascot_providers.dart';
import 'package:tutoring/features/mascot/presentation/screens/mascot_lab_screen.dart';
import 'package:tutoring/features/mascot/presentation/widgets/mascot_choice_pill.dart';
import 'package:tutoring/features/mascot/presentation/widgets/mascot_view.dart';

import 'helpers/fake_mascot_engine.dart';
import 'helpers/fake_repositories.dart';
import 'helpers/screen_sizes.dart';

Override _engineOverride(FakeMascotEngine engine) =>
    mascotEngineFactoryProvider.overrideWithValue(
      ({MascotFraming framing = MascotFraming.bust}) => engine,
    );

Widget _lab(FakeMascotEngine engine) => ProviderScope(
  overrides: [_engineOverride(engine)],
  child: MaterialApp(theme: AppTheme.light, home: const MascotLabScreen()),
);

Finder _sliderOf(Key rowKey) =>
    find.descendant(of: find.byKey(rowKey), matching: find.byType(Slider));

Finder get _controlsScrollable => find.descendant(
  of: find.byType(ListView),
  matching: find.byType(Scrollable),
);

void main() {
  testAtScreenSizes(
    'shows the character beside its controls',
    () => _lab(FakeMascotEngine()),
    sizes: TestScreenSizes.allWithNarrowTablet,
    verify: (tester, size) async {
      expect(find.text('캐릭터 실험실'), findsOneWidget);
      expect(find.byKey(FakeMascotEngine.viewKey), findsOneWidget);
      expect(find.byKey(MascotView.loadingKey), findsNothing);
      expect(
        find.byKey(MascotLabScreen.moodKey(MascotMood.yawn)),
        findsOneWidget,
      );

      // The character stays in view while the controls scroll to the end.
      final stage = find.byKey(MascotLabScreen.stageKey);
      final before = tester.getRect(stage);
      await tester.scrollUntilVisible(
        find.byKey(MascotLabScreen.statsKey),
        300,
        scrollable: _controlsScrollable,
      );
      expect(tester.takeException(), isNull);
      expect(tester.getRect(stage), before);
      expect(before.height, greaterThanOrEqualTo(200));
    },
  );

  testWidgets('the character is left of the controls only on desktop', (
    tester,
  ) async {
    await tester.pumpAtSize(_lab(FakeMascotEngine()), TestScreenSizes.desktop);
    final stage = tester.getRect(find.byKey(MascotLabScreen.stageKey));
    final mood = tester.getRect(
      find.byKey(MascotLabScreen.moodKey(MascotMood.neutral)),
    );
    expect(stage.right, lessThan(mood.left));

    await tester.pumpAtSize(_lab(FakeMascotEngine()), TestScreenSizes.tablet);
    final stackedStage = tester.getRect(find.byKey(MascotLabScreen.stageKey));
    final stackedMood = tester.getRect(
      find.byKey(MascotLabScreen.moodKey(MascotMood.neutral)),
    );
    expect(stackedStage.bottom, lessThan(stackedMood.top));
  });

  testWidgets('mood, gesture, framing and sliders drive the character', (
    tester,
  ) async {
    final engine = FakeMascotEngine();
    await tester.pumpAtSize(_lab(engine), TestScreenSizes.desktop);

    await tester.tap(find.byKey(MascotLabScreen.moodKey(MascotMood.happy)));
    await tester.pump();
    expect(engine.calls, ['resetFace', 'setExpression happy 1.00']);
    expect(
      tester
          .widget<MascotChoicePill>(
            find.byKey(MascotLabScreen.moodKey(MascotMood.happy)),
          )
          .selected,
      isTrue,
    );
    expect(
      tester
          .widget<Slider>(
            _sliderOf(MascotLabScreen.expressionKey(MascotExpression.happy)),
          )
          .value,
      1,
    );

    await tester.tap(
      find.byKey(MascotLabScreen.gestureKey(MascotGesture.wave)),
    );
    expect(engine.calls.last, 'playGesture wave');

    await tester.tap(
      find.byKey(MascotLabScreen.framingKey(MascotFraming.full)),
    );
    await tester.pump();
    expect(engine.calls.last, 'setFraming full');

    // Moving a slider by hand changes that one expression and clears the
    // selected mood.
    engine.calls.clear();
    final sad = _sliderOf(MascotLabScreen.expressionKey(MascotExpression.sad));
    await tester.ensureVisible(sad);
    await tester.pump();
    await tester.tapAt(tester.getCenter(sad));
    await tester.pump();
    expect(engine.calls, ['setExpression sad 0.50']);
    // Back up to the moods, which the list let go of while scrolled down.
    await tester.scrollUntilVisible(
      find.byKey(MascotLabScreen.moodKey(MascotMood.happy)),
      -200,
      scrollable: _controlsScrollable,
    );
    expect(
      tester
          .widget<MascotChoicePill>(
            find.byKey(MascotLabScreen.moodKey(MascotMood.happy)),
          )
          .selected,
      isFalse,
    );

    await tester.ensureVisible(find.byKey(MascotLabScreen.resetKey));
    await tester.pump();
    await tester.tap(find.byKey(MascotLabScreen.resetKey));
    await tester.pump();
    expect(engine.calls.last, 'resetFace');
    expect(tester.widget<Slider>(sad).value, 0);
  });

  testWidgets('an exercise is started, counted and stopped', (tester) async {
    final engine = FakeMascotEngine();
    await tester.pumpAtSize(_lab(engine), TestScreenSizes.desktop);
    final status = find.byKey(MascotLabScreen.exerciseStatusKey);
    final jacks = find.byKey(
      MascotLabScreen.exerciseKey(MascotExercise.jumpingJacks),
    );
    bool selected(Finder pill) =>
        tester.widget<MascotChoicePill>(pill).selected;

    for (final exercise in MascotExercise.values) {
      expect(
        find.byKey(MascotLabScreen.exerciseKey(exercise)),
        findsOneWidget,
        reason: exercise.name,
      );
    }
    expect(tester.widget<Text>(status).data, contains('따라 해 보세요'));
    expect(find.byKey(MascotLabScreen.exerciseStopKey), findsNothing);

    await tester.tap(jacks);
    await tester.pump();
    expect(engine.calls, ['playExercise jumpingJacks']);
    expect(selected(jacks), isTrue);
    expect(tester.widget<Text>(status).data, '팔 벌려 뛰기 (10번) · 준비');

    engine.reportExerciseCount(3);
    await tester.pump();
    expect(tester.widget<Text>(status).data, '팔 벌려 뛰기 (10번) · 3 / 10');

    // Another exercise takes over.
    final shrug = find.byKey(MascotLabScreen.exerciseKey(MascotExercise.shrug));
    await tester.tap(shrug);
    await tester.pump();
    expect(engine.calls.last, 'playExercise shrug');
    expect(selected(jacks), isFalse);
    expect(selected(shrug), isTrue);

    await tester.tap(find.byKey(MascotLabScreen.exerciseStopKey));
    await tester.pump();
    expect(engine.calls.last, 'stopExercise');
    expect(selected(shrug), isFalse);
    expect(find.byKey(MascotLabScreen.exerciseStopKey), findsNothing);

    // The character finishes one by itself.
    await tester.tap(jacks);
    await tester.pump();
    engine.reportExerciseDone();
    await tester.pump();
    expect(selected(jacks), isFalse);
    expect(tester.widget<Text>(status).data, contains('따라 해 보세요'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('the fine face controls open on demand and move the face', (
    tester,
  ) async {
    final engine = FakeMascotEngine();
    await tester.pumpAtSize(_lab(engine), TestScreenSizes.desktop);

    await tester.scrollUntilVisible(
      find.byKey(MascotLabScreen.morphsKey),
      200,
      scrollable: _controlsScrollable,
    );
    expect(find.text('세부 얼굴 조절 (6개)'), findsOneWidget);
    expect(find.byKey(MascotLabScreen.morphKey('browDownLeft')), findsNothing);

    await tester.tap(find.text('세부 얼굴 조절 (6개)'));
    await tester.pumpAndSettle();
    final browDown = find.byKey(MascotLabScreen.morphKey('browDownLeft'));
    await tester.scrollUntilVisible(
      browDown,
      200,
      scrollable: _controlsScrollable,
    );
    // Grouped by face part, labelled in Korean.
    expect(find.text('눈썹'), findsOneWidget);
    expect(
      find.descendant(of: browDown, matching: find.text('왼쪽 내리기')),
      findsOneWidget,
    );

    await tester.tapAt(
      tester.getCenter(_sliderOf(MascotLabScreen.morphKey('browDownLeft'))),
    );
    await tester.pump();
    expect(engine.calls.last, 'setMorph browDownLeft 0.50');
  });

  testWidgets('the weight of the character is measured every second', (
    tester,
  ) async {
    final engine = FakeMascotEngine();
    // Pumped directly (not through pumpAtSize) so the screen's one-second
    // timer runs on the test clock and `pump` can move it forward.
    tester.setScreenSize(TestScreenSizes.desktop);
    await tester.pumpWidget(_lab(engine));
    await tester.pump();
    await tester.scrollUntilVisible(
      find.byKey(MascotLabScreen.statsKey),
      300,
      scrollable: _controlsScrollable,
    );
    expect(find.text('캐릭터가 뜨면 측정값이 나와요.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('60번'), findsOneWidget);
    expect(find.text('1.2 ms'), findsOneWidget);
    expect(find.text('19,052개'), findsOneWidget);
    expect(find.text('880 × 1100 px'), findsOneWidget);
    expect(find.text('64 ms'), findsOneWidget);
    expect(find.text('48 MB'), findsOneWidget);

    await tester.tap(find.byKey(MascotLabScreen.fpsKey(30)));
    await tester.pump();
    expect(engine.calls.last, 'setMaxFps 30');
  });

  testAtScreenSizes(
    'where it cannot be drawn it says so and the controls are off',
    () => _lab(FakeMascotEngine(isSupported: false)),
    verify: (tester, size) async {
      expect(find.byKey(MascotView.unsupportedKey), findsOneWidget);
      expect(find.text('이 기기에서는 캐릭터를 볼 수 없어요.'), findsOneWidget);
      expect(find.byKey(FakeMascotEngine.viewKey), findsNothing);
      expect(
        tester
            .widget<MascotChoicePill>(
              find.byKey(MascotLabScreen.moodKey(MascotMood.happy)),
            )
            .onTap,
        isNull,
      );
      expect(
        tester
            .widget<OutlinedButton>(
              find.byKey(MascotLabScreen.gestureKey(MascotGesture.wave)),
            )
            .onPressed,
        isNull,
      );
      // No expression sliders: the character was never loaded.
      expect(
        find.byKey(MascotLabScreen.expressionKey(MascotExpression.happy)),
        findsNothing,
      );
    },
  );

  testWidgets('a character that fails to load shows a notice', (tester) async {
    await tester.pumpAtSize(
      _lab(FakeMascotEngine(failLoading: true)),
      TestScreenSizes.phone,
    );

    expect(find.byKey(MascotView.failedKey), findsOneWidget);
    expect(find.textContaining('캐릭터를 불러오지 못했어요.'), findsOneWidget);
    expect(find.byKey(MascotView.loadingKey), findsNothing);
  });

  testWidgets('leaving the screen stops the character', (tester) async {
    final engine = FakeMascotEngine();
    await tester.pumpAtSize(_lab(engine), TestScreenSizes.phone);
    expect(engine.disposed, isFalse);

    await tester.pumpWidget(const SizedBox());

    expect(engine.disposed, isTrue);
  });

  testWidgets('the lab opens at /mascot-lab without signing in', (
    tester,
  ) async {
    final engine = FakeMascotEngine();
    await tester.pumpAtSize(
      ProviderScope(
        overrides: [
          ...signedInOverrides(user: tuteeUser),
          authRepositoryProvider.overrideWithValue(
            FakeAuthRepository(user: null),
          ),
          _engineOverride(engine),
        ],
        child: Consumer(
          builder:
              (context, ref, _) => MaterialApp.router(
                theme: AppTheme.light,
                routerConfig: ref.watch(appRouterProvider),
              ),
        ),
      ),
      TestScreenSizes.desktop,
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    container.read(appRouterProvider).go(AppRoutes.mascotLab);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    for (var frame = 0; frame < 4; frame++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.byType(MascotLabScreen), findsOneWidget);
    expect(find.byKey(FakeMascotEngine.viewKey), findsOneWidget);
  });
}
