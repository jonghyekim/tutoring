import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:tutoring/core/router/app_routes.dart';
import 'package:tutoring/core/theme/app_tokens.dart';
import 'package:tutoring/features/auth/domain/entities/user_role.dart';
import 'package:tutoring/features/classes/domain/entities/study_class.dart';
import 'package:tutoring/features/home/presentation/home_screen.dart';
import 'package:tutoring/features/home/presentation/widgets/home_bottom_nav.dart';
import 'package:tutoring/features/mascot/presentation/controllers/mascot_providers.dart';
import 'package:tutoring/features/mascot/presentation/controllers/mascot_talk_controller.dart';
import 'package:tutoring/features/mascot/presentation/services/mascot_prefs.dart';
import 'package:tutoring/features/mascot/presentation/widgets/mascot_bubble.dart';
import 'package:tutoring/features/mascot/presentation/widgets/mascot_corner.dart';
import 'package:tutoring/features/profile/presentation/screens/my_screen.dart';
import 'package:tutoring/features/quizzes/presentation/screens/quiz_solve_screen.dart';
import 'package:tutoring/features/quizzes/presentation/widgets/quick_check_solver.dart';
import 'package:tutoring/features/reviews/presentation/screens/review_session_screen.dart';

import 'helpers/fake_mascot_engine.dart';
import 'helpers/fake_repositories.dart';
import 'helpers/screen_sizes.dart';

/// The three test sizes and a small phone, where space is tightest.
const _smallPhone = Size(375, 667);
const _sizes = [..._allSizes, _smallPhone];
const _allSizes = TestScreenSizes.all;

class _Stub extends StatelessWidget {
  const _Stub(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Scaffold(body: Center(child: Text(text)));
}

GoRouter _router(String start) => GoRouter(
  initialLocation: start,
  routes: [
    GoRoute(path: AppRoutes.home, builder: (_, _) => const HomeScreen()),
    GoRoute(path: AppRoutes.my, builder: (_, _) => const MyScreen()),
    GoRoute(
      path: AppRoutes.calendar,
      builder: (_, _) => const _Stub('calendar page'),
    ),
    GoRoute(
      path: AppRoutes.classPath,
      builder: (_, state) => _Stub('class ${state.pathParameters['classId']}'),
    ),
  ],
);

List<StudyClass> _classes(int count) => [
  for (var index = 1; index <= count; index++)
    sampleClass(id: 'class-$index', title: '스터디 $index'),
];

Finder get _hamster => find.byKey(MascotCorner.hamsterKey);
Finder get _bubble => find.byType(MascotBubble);

MascotTalkController _talk(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(MascotCorner)),
).read(mascotTalkProvider.notifier);

/// Whether two rectangles share any area.
bool _overlap(Rect a, Rect b) => a.overlaps(b);

void main() {
  group('home', () {
    DateTime now = DateTime(2026, 12, 6, 14);
    setUp(() => now = DateTime(2026, 12, 6, 14));

    Widget home({
      List<FakeMascotEngine>? engines,
      MascotPrefs? prefs,
      UserRole role = UserRole.tutee,
      int classCount = 5,
    }) => buildSignedInApp(
      router: _router(AppRoutes.home),
      user: role == UserRole.tutor ? tutorUser : tuteeUser,
      role: role,
      classes: _classes(classCount),
      reviews: FakeReviewRepository(sampleReviews()),
      extraOverrides: fakeMascotOverrides(
        engines: engines,
        prefs: prefs,
        clock: () => now,
      ),
    );

    /// 25 minutes of use, an input every 30 seconds.
    void useFor25Minutes(WidgetTester tester) {
      final talk = _talk(tester)..recordActivity();
      for (var step = 0; step < 50; step++) {
        now = now.add(const Duration(seconds: 30));
        talk.recordActivity();
      }
    }

    for (final size in _sizes) {
      final label = '${size.width.toInt()}x${size.height.toInt()}';

      testWidgets('the mascot stands bottom left, clear of the tabs · $label', (
        tester,
      ) async {
        await tester.pumpAtSize(home(), size);
        expect(tester.takeException(), isNull);
        final hamster = tester.getRect(_hamster);
        expect(hamster.left, moreOrLessEquals(MascotCorner.margin));

        final tabs = find.byType(HomeBottomNav);
        if (size.width >= 1200) {
          expect(tabs, findsNothing);
          expect(
            hamster.bottom,
            moreOrLessEquals(size.height - MascotCorner.margin),
          );
          // On a wide window it stands in the empty margin beside the
          // 1024 column.
          final firstCard = tester.getRect(
            find.byKey(HomeScreen.classCardKey('class-1')),
          );
          expect(hamster.right, lessThan(firstCard.left));
        } else {
          final tabsTop = tester.getRect(tabs).top;
          expect(
            hamster.bottom,
            moreOrLessEquals(tabsTop - MascotCorner.margin),
          );
        }
      });

      testWidgets('the last card scrolls clear of the mascot · $label', (
        tester,
      ) async {
        await tester.pumpAtSize(home(), size);
        final list = find.byType(Scrollable).first;
        await tester.scrollUntilVisible(
          find.text('둘러보기'),
          300,
          scrollable: list,
        );
        await tester.drag(list, const Offset(0, -2000));
        await tester.pump();

        final hamster = tester.getRect(_hamster);
        final lastCardButton = tester.getRect(find.text('둘러보기'));
        expect(lastCardButton.bottom, lessThan(hamster.top));
        for (var index = 1; index <= 5; index++) {
          final card = find.byKey(HomeScreen.classCardKey('class-$index'));
          expect(_overlap(tester.getRect(card), hamster), isFalse);
        }
        expect(tester.takeException(), isNull);
      });

      testWidgets('speaks up after 25 minutes of use · $label', (tester) async {
        await tester.pumpAtSize(home(), size);
        useFor25Minutes(tester);
        await tester.pumpAndSettle();

        expect(find.textContaining('벌써 25분째 공부 중이야.'), findsOneWidget);
        final bubble = tester.getRect(_bubble);
        expect(
          bubble.right,
          lessThanOrEqualTo(size.width - MascotCorner.margin + 0.01),
        );
        final tabs = find.byType(HomeBottomNav);
        if (tabs.evaluate().isNotEmpty) {
          expect(bubble.bottom, lessThan(tester.getRect(tabs).top));
        }
        expect(tester.takeException(), isNull);
        await tester.pump(MascotCorner.calmDelay);
      });
    }

    testWidgets('a tutor has the mascot too', (tester) async {
      await tester.pumpAtSize(
        home(role: UserRole.tutor),
        TestScreenSizes.tablet,
      );
      expect(_hamster, findsOneWidget);
      useFor25Minutes(tester);
      await tester.pumpAndSettle();
      expect(_bubble, findsOneWidget);
      await tester.pump(MascotCorner.calmDelay);
    });

    testWidgets('an empty home has it as well', (tester) async {
      for (final size in _allSizes) {
        await tester.pumpAtSize(home(classCount: 0), size);
        expect(find.text('아직 참여한 클래스가 없어요.'), findsOneWidget);
        expect(_hamster, findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('opening a class lets the character go; coming back brings '
        'a new one', (tester) async {
      final engines = <FakeMascotEngine>[];
      await tester.pumpAtSize(home(engines: engines), TestScreenSizes.desktop);
      expect(engines, hasLength(1));

      await tester.tap(find.byKey(HomeScreen.classCardKey('class-1')));
      await tester.pumpAndSettle();
      expect(find.text('class class-1'), findsOneWidget);
      expect(engines.single.disposed, isTrue);

      GoRouter.of(tester.element(find.text('class class-1'))).pop();
      await tester.pumpAndSettle();
      expect(engines, hasLength(2));
      expect(engines.last.disposed, isFalse);
      expect(_hamster, findsOneWidget);
    });

    testWidgets('without the mascot the home keeps its old bottom space', (
      tester,
    ) async {
      double scrollEnd(WidgetTester tester) =>
          tester
              .state<ScrollableState>(find.byType(Scrollable).first)
              .position
              .maxScrollExtent;

      await tester.pumpAtSize(home(), TestScreenSizes.phone);
      final withMascot = scrollEnd(tester);

      await tester.pumpAtSize(
        home(prefs: MemoryMascotPrefs(hidden: true)),
        TestScreenSizes.phone,
      );
      expect(_hamster, findsNothing);
      expect(
        withMascot - scrollEnd(tester),
        moreOrLessEquals(MascotCorner.reservedHeight(ScreenType.mobile)),
      );
    });
  });

  group('quiz result', () {
    Widget quiz() => buildSignedInApp(
      home: const QuizSolveScreen(classId: 'class-1', quizId: 'quiz-1'),
      user: tuteeUser,
      extraOverrides: fakeMascotOverrides(),
    );

    /// Answers the three questions; [wrong] of them wrongly.
    Future<void> finish(WidgetTester tester, {int wrong = 1}) async {
      for (var index = 0; index < 3; index++) {
        final option = index < wrong ? 'data[key]' : 'data.get(key)';
        await tester.tap(find.text(option));
        await tester.pump();
        await tester.tap(find.text('정답 확인'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(_hamster, findsNothing);
        await tester.tap(find.text(index == 2 ? '퀴즈 완료' : '다음 문제'));
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }

    for (final size in _sizes) {
      final label = '${size.width.toInt()}x${size.height.toInt()}';
      // 1 wrong: the plain result. 2 wrong: the tallest one, with the
      // 오답 노트 button added.
      for (final wrong in [1, 2]) {
        testWidgets('the mascot speaks beside the result, covering no '
            'button · $label · $wrong wrong', (tester) async {
          await tester.pumpAtSize(quiz(), size);
          expect(_hamster, findsNothing);
          await finish(tester, wrong: wrong);

          expect(find.textContaining('퀴즈 끝! 수고했어.'), findsOneWidget);
          expect(tester.takeException(), isNull);

          final hamster = tester.getRect(_hamster);
          final bubble = tester.getRect(_bubble);
          final buttons = [
            find.widgetWithText(
              FilledButton,
              wrong == 2 ? '오답 노트 보러가기' : '퀴즈 목록으로',
            ),
            if (wrong == 2) find.widgetWithText(OutlinedButton, '퀴즈 목록으로'),
            find.widgetWithText(OutlinedButton, '관련 노트 보기'),
          ];
          // On a small phone the result scrolls; at its end every button
          // is clear of the mascot and its bubble.
          await tester.drag(
            find.byType(SingleChildScrollView),
            const Offset(0, -1000),
          );
          await tester.pumpAndSettle();
          for (final button in buttons) {
            final rect = tester.getRect(button);
            expect(_overlap(rect, hamster), isFalse);
            expect(_overlap(rect, bubble), isFalse);
          }
          expect(tester.takeException(), isNull);
          await tester.pump(MascotCorner.calmDelay);
        });
      }
    }

    testWidgets('할래 on the result screen goes on to an exercise', (
      tester,
    ) async {
      await tester.pumpAtSize(quiz(), TestScreenSizes.phone);
      await finish(tester);
      await tester.tap(find.text('할래'));
      await tester.pumpAndSettle();
      expect(find.text('팔 벌려 뛰기'), findsOneWidget);
      expect(find.textContaining('날 따라 해 봐!'), findsOneWidget);
      expect(find.text('다 했어'), findsOneWidget);
      expect(find.text('다른 거'), findsOneWidget);
      expect(find.text('퀴즈를 완료했어요.'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pump(MascotCorner.calmDelay);
    });

    testWidgets('where the mascot cannot be drawn the result is unchanged', (
      tester,
    ) async {
      await tester.pumpAtSize(
        buildSignedInApp(
          home: const QuizSolveScreen(classId: 'class-1', quizId: 'quiz-1'),
          user: tuteeUser,
        ),
        TestScreenSizes.phone,
      );
      await finish(tester);
      expect(find.text('퀴즈를 완료했어요.'), findsOneWidget);
      expect(_hamster, findsNothing);
      expect(_bubble, findsNothing);
      expect(find.byType(SingleChildScrollView), findsNothing);
    });
  });

  group('review result', () {
    Widget review() => buildSignedInApp(
      home: const ReviewSessionScreen(
        classId: 'class-1',
        reviewIds: ['class-1_quiz-1_question-1', 'class-1_quiz-1_question-2'],
      ),
      user: tuteeUser,
      reviews: FakeReviewRepository(sampleReviews()),
      extraOverrides: fakeMascotOverrides(),
    );

    for (final size in _sizes) {
      testWidgets('the mascot speaks beside the result · '
          '${size.width.toInt()}x${size.height.toInt()}', (tester) async {
        await tester.pumpAtSize(review(), size);
        // The question page itself overflows by 13 px at 375 wide, with or
        // without the mascot. Not what this test is about.
        if (size == _smallPhone) tester.takeException();
        for (final last in [false, true]) {
          await tester.tap(find.text(last ? 'data[key]' : 'data.get(key)'));
          await tester.pump();
          await tester.tap(find.text('정답 확인'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(_hamster, findsNothing);
          await tester.tap(find.text(last ? '결과 보기' : '다음 복습'));
          await tester.pump();
        }
        await tester.pumpAndSettle();

        expect(find.text('복습을 마쳤어요.'), findsOneWidget);
        expect(find.textContaining('복습 끝! 수고했어.'), findsOneWidget);
        expect(tester.takeException(), isNull);

        final button = tester.getRect(
          find.widgetWithText(FilledButton, '복습 목록으로'),
        );
        expect(_overlap(button, tester.getRect(_hamster)), isFalse);
        expect(_overlap(button, tester.getRect(_bubble)), isFalse);
        await tester.pump(MascotCorner.calmDelay);
      });
    }
  });

  testWidgets('a Quick Check inside a note does not make it speak', (
    tester,
  ) async {
    await tester.pumpAtSize(
      buildSignedInApp(
        home: const Scaffold(
          floatingActionButton: MascotCorner(),
          floatingActionButtonLocation: FloatingActionButtonLocation.startFloat,
          body: SingleChildScrollView(
            child: QuickCheckSolver(
              classId: 'class-1',
              quizId: 'quiz-1',
              questionId: 'question-1',
              noteId: 'note-3',
            ),
          ),
        ),
        user: tuteeUser,
        extraOverrides: fakeMascotOverrides(),
      ),
      TestScreenSizes.tablet,
    );
    await tester.tap(find.text('data.get(key)'));
    await tester.pump();
    await tester.tap(find.text('정답 확인'));
    await tester.pumpAndSettle();
    final save = find.text('결과 저장');
    if (save.evaluate().isNotEmpty) {
      await tester.tap(save);
      await tester.pumpAndSettle();
    }
    expect(find.text('저장됨'), findsOneWidget);
    expect(_hamster, findsOneWidget);
    expect(_bubble, findsNothing);
  });

  group('마이', () {
    Widget my({MascotPrefs? prefs, bool withMascot = true}) => buildSignedInApp(
      router: _router(AppRoutes.my),
      user: tuteeUser,
      reviews: FakeReviewRepository(sampleReviews()),
      extraOverrides: withMascot ? fakeMascotOverrides(prefs: prefs) : const [],
    );

    testAtScreenSizes(
      'has a switch for the mascot',
      () => my(),
      sizes: TestScreenSizes.allWithNarrowTablet,
      verify: (tester, size) async {
        expect(find.text('햄스터 보기'), findsOneWidget);
        final toggle = tester.widget<Switch>(
          find.byKey(MyScreen.mascotSwitchKey),
        );
        expect(toggle.value, isTrue);
      },
    );

    testWidgets('the switch turns the mascot off and on again', (tester) async {
      final prefs = MemoryMascotPrefs();
      await tester.pumpAtSize(my(prefs: prefs), TestScreenSizes.phone);
      final toggle = find.byKey(MyScreen.mascotSwitchKey);
      await tester.ensureVisible(toggle);
      await tester.pump();

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(prefs.hidden, isTrue);
      expect(tester.widget<Switch>(toggle).value, isFalse);

      // The row itself works like the switch.
      await tester.tap(find.text('햄스터 보기'));
      await tester.pumpAndSettle();
      expect(prefs.hidden, isFalse);
      expect(tester.widget<Switch>(toggle).value, isTrue);
    });

    testWidgets('shows it off when 그만 보기 was chosen', (tester) async {
      await tester.pumpAtSize(
        my(prefs: MemoryMascotPrefs(hidden: true)),
        TestScreenSizes.phone,
      );
      expect(
        tester.widget<Switch>(find.byKey(MyScreen.mascotSwitchKey)).value,
        isFalse,
      );
    });

    testWidgets('has no switch where the mascot cannot be drawn', (
      tester,
    ) async {
      await tester.pumpAtSize(my(withMascot: false), TestScreenSizes.phone);
      expect(find.text('이름 수정'), findsOneWidget);
      expect(find.text('햄스터 보기'), findsNothing);
    });
  });
}
