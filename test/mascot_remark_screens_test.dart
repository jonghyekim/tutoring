import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:tutoring/core/router/app_routes.dart';
import 'package:tutoring/features/auth/domain/entities/user_role.dart';
import 'package:tutoring/features/classes/domain/entities/study_class.dart';
import 'package:tutoring/features/home/presentation/controllers/home_summary.dart';
import 'package:tutoring/features/home/presentation/home_screen.dart';
import 'package:tutoring/features/home/presentation/widgets/home_bottom_nav.dart';
import 'package:tutoring/features/mascot/domain/mascot_lines.dart';
import 'package:tutoring/features/mascot/presentation/controllers/mascot_providers.dart';
import 'package:tutoring/features/mascot/presentation/controllers/mascot_talk_controller.dart';
import 'package:tutoring/features/mascot/presentation/services/mascot_prefs.dart';
import 'package:tutoring/features/mascot/presentation/widgets/mascot_bubble.dart';
import 'package:tutoring/features/mascot/presentation/widgets/mascot_corner.dart';
import 'package:tutoring/features/notes/presentation/screens/note_reader_screen.dart';
import 'package:tutoring/features/profile/presentation/screens/my_screen.dart';
import 'package:tutoring/features/quizzes/domain/entities/quiz_attempt.dart';
import 'package:tutoring/features/quizzes/domain/entities/study_quiz.dart';
import 'package:tutoring/features/quizzes/presentation/controllers/quiz_due.dart';
import 'package:tutoring/features/quizzes/presentation/screens/quiz_solve_screen.dart';
import 'package:tutoring/features/reviews/presentation/screens/review_session_screen.dart';
import 'package:tutoring/features/videos/presentation/screens/video_player_screen.dart';

import 'helpers/fake_mascot_engine.dart';
import 'helpers/fake_repositories.dart';
import 'helpers/screen_sizes.dart';

// The mascot's remarks on the app's own screens, with "햄스터 한마디" on.
//
// These screens load through `pumpAtSize`, which lets real time pass, so a
// remark that opens meanwhile closes on a real timer. The tests close it
// with a tap instead; closing by itself is tested in
// `mascot_remarks_test.dart` and `mascot_peek_test.dart`.

const _sizes = TestScreenSizes.all;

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
    GoRoute(
      path: AppRoutes.noteReaderPath,
      builder:
          (_, state) => NoteReaderScreen(
            classId: state.pathParameters['classId']!,
            noteId: state.pathParameters['noteId']!,
          ),
    ),
  ],
);

List<StudyClass> _classes(int count) => [
  for (var index = 1; index <= count; index++)
    sampleClass(id: 'class-$index', title: '스터디 $index'),
];

Finder get _hamster => find.byKey(MascotCorner.hamsterKey);
Finder get _bubble => find.byType(MascotBubble);
Finder get _remark => find.byKey(MascotBubble.remarkKey);

MascotTalkController _talk(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(MascotCorner)),
).read(mascotTalkProvider.notifier);

String _label(Size size) => '${size.width.toInt()}x${size.height.toInt()}';

/// Lets a peeking mascot slip away after its bubble closed.
Future<void> _letLeave(WidgetTester tester) async {
  await tester.pump(MascotCorner.leaveDelay);
  await tester.pump(MascotCorner.slideTime);
  await tester.pump();
}

/// The remark sits beside the mascot, inside the window, on nothing in
/// [clearOf].
void _expectRemarkPlaced(
  WidgetTester tester,
  Size size, {
  List<Finder> clearOf = const [],
}) {
  final hamster = tester.getRect(_hamster);
  final bubble = tester.getRect(_bubble);
  expect(hamster.left, moreOrLessEquals(MascotCorner.margin));
  // Positions in the floating button slot carry a rounding error.
  expect(bubble.left, greaterThanOrEqualTo(hamster.right - 0.01));
  expect(
    bubble.right,
    lessThanOrEqualTo(size.width - MascotCorner.margin + 0.01),
  );
  expect(bubble.top, greaterThanOrEqualTo(0));
  for (final other in clearOf) {
    final rect = tester.getRect(other);
    expect(rect.overlaps(hamster), isFalse, reason: 'mascot on $other');
    expect(rect.overlaps(bubble), isFalse, reason: 'bubble on $other');
  }
}

void main() {
  group('home', () {
    var now = DateTime(2026, 12, 7, 14);
    setUp(() => now = DateTime(2026, 12, 7, 14));

    Widget home({
      UserRole role = UserRole.tutee,
      List<StudyQuiz>? quizzes,
      List<QuizAttempt>? attempts,
      List<StudyClass>? classes,
    }) => buildSignedInApp(
      router: _router(AppRoutes.home),
      user: role == UserRole.tutor ? tutorUser : tuteeUser,
      role: role,
      classes: classes ?? _classes(5),
      quizzes: quizzes,
      attempts: attempts,
      reviews: FakeReviewRepository(sampleReviews()),
      extraOverrides: [
        ...fakeMascotOverrides(chatty: true, clock: () => now),
        homeClockProvider.overrideWithValue(() => now),
      ],
    );

    /// Closes the welcome and lets [minutes] pass until the learner moves.
    Future<void> afterWelcome(WidgetTester tester, {int minutes = 1}) async {
      await tester.tap(_remark);
      await tester.pump();
      now = now.add(Duration(minutes: minutes));
      _talk(tester).recordActivity();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
    }

    for (final size in [..._sizes, const Size(375, 667)]) {
      testWidgets('the mascot welcomes the learner · ${_label(size)}', (
        tester,
      ) async {
        await tester.pumpAtSize(home(), size);
        expect(tester.takeException(), isNull);
        expect(find.text(MascotLines.welcome.first.message), findsOneWidget);
        expect(find.byKey(MascotBubble.closeKey), findsNothing);
        final tabs = find.byType(HomeBottomNav);
        _expectRemarkPlaced(
          tester,
          size,
          clearOf: [if (tabs.evaluate().isNotEmpty) tabs],
        );

        // A tap closes the remark; the mascot stays where it stands.
        await tester.tap(_remark);
        await tester.pump();
        expect(_bubble, findsNothing);
        expect(_hamster, findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pump(MascotCorner.calmDelay);
      });
    }

    testWidgets('a tutor is welcomed as a tutor', (tester) async {
      await tester.pumpAtSize(home(role: UserRole.tutor), TestScreenSizes.tablet);
      expect(find.text(MascotLines.welcomeTutor.first.message), findsOneWidget);
    });

    testWidgets('late at night the welcome is another one', (tester) async {
      now = DateTime(2026, 12, 7, 23, 30);
      await tester.pumpAtSize(home(), TestScreenSizes.phone);
      expect(find.text(MascotLines.welcomeNight.first.message), findsOneWidget);
    });

    testWidgets('an unfinished quiz due today is mentioned a minute later', (
      tester,
    ) async {
      await tester.pumpAtSize(
        home(
          classes: _classes(1),
          quizzes: [sampleQuiz(id: 'quiz-1', dueAt: endOfDay(now))],
          attempts: const [],
        ),
        TestScreenSizes.phone,
      );
      expect(find.text(MascotLines.welcome.first.message), findsOneWidget);

      await afterWelcome(tester);
      expect(find.text(MascotLines.dueToday.first.message), findsOneWidget);
      _expectRemarkPlaced(
        tester,
        TestScreenSizes.phone,
        clearOf: [find.byType(HomeBottomNav)],
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('one due tomorrow as well', (tester) async {
      await tester.pumpAtSize(
        home(
          classes: _classes(1),
          quizzes: [
            sampleQuiz(
              id: 'quiz-1',
              dueAt: endOfDay(now.add(const Duration(days: 1))),
            ),
          ],
          attempts: const [],
        ),
        TestScreenSizes.desktop,
      );
      await afterWelcome(tester);
      expect(find.text(MascotLines.dueTomorrow.first.message), findsOneWidget);
    });

    testWidgets('a finished quiz, a later deadline and a quiz of the '
        'tutor\'s own class are not', (tester) async {
      Future<void> expectNoReminder(Widget app) async {
        await tester.pumpAtSize(app, TestScreenSizes.phone);
        await afterWelcome(tester);
        expect(_bubble, findsNothing);
        await tester.pumpWidget(const SizedBox());
      }

      final dueToday = sampleQuiz(id: 'quiz-1', dueAt: endOfDay(now));
      await expectNoReminder(
        home(
          classes: _classes(1),
          quizzes: [dueToday],
          attempts: [sampleAttempt(id: 'attempt-1', quizId: 'quiz-1')],
        ),
      );
      await expectNoReminder(
        home(
          classes: _classes(1),
          quizzes: [
            sampleQuiz(
              id: 'quiz-1',
              dueAt: endOfDay(now.add(const Duration(days: 2))),
            ),
          ],
          attempts: const [],
        ),
      );
      await expectNoReminder(
        home(
          role: UserRole.tutor,
          classes: _classes(1),
          quizzes: [dueToday],
          attempts: const [],
        ),
      );
    });

    testWidgets('after two minutes on home the mascot talks to itself', (
      tester,
    ) async {
      await tester.pumpAtSize(home(), TestScreenSizes.tablet);
      await afterWelcome(tester, minutes: 2);
      expect(find.text(MascotLines.idle.first.message), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('back from a class it says so', (tester) async {
      await tester.pumpAtSize(home(), TestScreenSizes.desktop);
      await tester.tap(_remark);
      await tester.pump();

      await tester.tap(find.byKey(HomeScreen.classCardKey('class-1')));
      await tester.pumpAndSettle();
      expect(find.text('class class-1'), findsOneWidget);

      now = now.add(const Duration(minutes: 5));
      GoRouter.of(tester.element(find.text('class class-1'))).pop();
      await tester.pumpAndSettle();
      expect(find.text(MascotLines.homeReturn.first.message), findsOneWidget);
      await tester.tap(_remark);
      await tester.pump(MascotCorner.calmDelay);
    });
  });

  group('quiz', () {
    final now = DateTime(2026, 12, 7, 14);

    Widget quiz({List<StudyQuiz>? quizzes}) => buildSignedInApp(
      home: const QuizSolveScreen(classId: 'class-1', quizId: 'quiz-1'),
      user: tuteeUser,
      quizzes: quizzes,
      extraOverrides: [
        ...fakeMascotOverrides(chatty: true),
        homeClockProvider.overrideWithValue(() => now),
      ],
    );

    for (final size in _sizes) {
      testWidgets('the mascot comes out to cheer at the start, clear of the '
          'answer button, and leaves · ${_label(size)}', (tester) async {
        await tester.pumpAtSize(quiz(), size);
        expect(tester.takeException(), isNull);
        expect(find.text(MascotLines.quizStart.first.message), findsOneWidget);
        _expectRemarkPlaced(tester, size, clearOf: [find.text('정답 확인')]);

        await tester.tap(_remark);
        await tester.pump();
        await _letLeave(tester);
        expect(_hamster, findsNothing);
        expect(_bubble, findsNothing);

        // The quiz goes on as before, and the result still gets its
        // suggestion.
        for (var index = 0; index < 3; index++) {
          await tester.tap(find.text('data.get(key)'));
          await tester.pump();
          await tester.tap(find.text('정답 확인'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(_hamster, findsNothing);
          await tester.tap(find.text(index == 2 ? '퀴즈 완료' : '다음 문제'));
          await tester.pump();
        }
        await tester.pumpAndSettle();
        expect(find.textContaining('퀴즈 끝! 수고했어.'), findsOneWidget);
        expect(find.text('할래'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pump(MascotCorner.calmDelay);
      });
    }

    testWidgets('a quiz with a deadline is an assignment: it gets the '
        'deadline lines', (tester) async {
      Future<void> expectStart(DateTime dueAt, String line) async {
        await tester.pumpAtSize(
          quiz(quizzes: [sampleQuiz(id: 'quiz-1', dueAt: dueAt)]),
          TestScreenSizes.phone,
        );
        expect(find.text(line), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      }

      await expectStart(
        endOfDay(now.add(const Duration(days: 3))),
        MascotLines.dueQuizLater.first.message,
      );
      await expectStart(endOfDay(now), MascotLines.dueQuizToday.first.message);
      await expectStart(
        endOfDay(now.subtract(const Duration(days: 1))),
        MascotLines.dueQuizOverdue.first.message,
      );
    });
  });

  group('review', () {
    Widget review() => buildSignedInApp(
      home: const ReviewSessionScreen(
        classId: 'class-1',
        reviewIds: [
          'class-1_quiz-1_question-1',
          'class-1_quiz-1_question-2',
        ],
      ),
      user: tuteeUser,
      reviews: FakeReviewRepository(sampleReviews()),
      extraOverrides: fakeMascotOverrides(chatty: true),
    );

    for (final size in _sizes) {
      testWidgets('the mascot comes out at the start · ${_label(size)}', (
        tester,
      ) async {
        await tester.pumpAtSize(review(), size);
        expect(tester.takeException(), isNull);
        expect(
          find.text(MascotLines.reviewStart.first.message),
          findsOneWidget,
        );
        _expectRemarkPlaced(tester, size, clearOf: [find.text('정답 확인')]);

        await tester.tap(_remark);
        await tester.pump();
        await _letLeave(tester);
        expect(_hamster, findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('note', () {
    Widget note() => buildSignedInApp(
      router: _router(AppRoutes.noteReader('class-1', 'note-2')),
      user: tuteeUser,
      blocks: sampleBlocks(),
      extraOverrides: fakeMascotOverrides(chatty: true),
    );

    for (final size in _sizes) {
      testWidgets('the mascot comes out when a note opens, clear of the AI '
          'button · ${_label(size)}', (tester) async {
        await tester.pumpAtSize(note(), size);
        expect(tester.takeException(), isNull);
        expect(find.text(MascotLines.noteOpened.first.message), findsOneWidget);
        _expectRemarkPlaced(
          tester,
          size,
          clearOf: [find.byKey(const Key('ai-ask-fab'))],
        );

        await tester.tap(_remark);
        await tester.pump();
        await _letLeave(tester);
        expect(_hamster, findsNothing);
        expect(find.byKey(const Key('ai-ask-fab')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('video', () {
    Widget video(String videoId) => buildSignedInApp(
      home: VideoPlayerScreen(classId: 'class-1', videoId: videoId),
      user: tuteeUser,
      videos: [sampleVideo(id: 'video-1')],
      extraOverrides: fakeMascotOverrides(chatty: true),
    );

    for (final size in _sizes) {
      testWidgets('the mascot comes out when a video opens · ${_label(size)}', (
        tester,
      ) async {
        await tester.pumpAtSize(video('video-1'), size);
        expect(tester.takeException(), isNull);
        expect(find.text(MascotLines.videoOpened.first.message), findsOneWidget);
        _expectRemarkPlaced(tester, size);

        await tester.tap(_remark);
        await tester.pump();
        await _letLeave(tester);
        expect(_hamster, findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('but not for a video that is not there', (tester) async {
      await tester.pumpAtSize(video('video-gone'), TestScreenSizes.phone);
      expect(find.text('영상을 찾을 수 없어요.'), findsOneWidget);
      expect(_hamster, findsNothing);
      expect(_bubble, findsNothing);
    });
  });

  group('마이', () {
    Widget my({MascotPrefs? prefs, bool withMascot = true}) => buildSignedInApp(
      router: _router(AppRoutes.my),
      user: tuteeUser,
      reviews: FakeReviewRepository(sampleReviews()),
      extraOverrides:
          withMascot
              ? fakeMascotOverrides(prefs: prefs, chatty: true)
              : const [],
    );
    final chatSwitch = find.byKey(MyScreen.mascotChatSwitchKey);

    testAtScreenSizes(
      'has a switch for the remarks under the one for the mascot',
      () => my(),
      sizes: TestScreenSizes.allWithNarrowTablet,
      verify: (tester, size) async {
        expect(find.text('햄스터 한마디'), findsOneWidget);
        expect(tester.widget<Switch>(chatSwitch).value, isTrue);
        expect(
          tester.getRect(find.text('햄스터 한마디')).top,
          greaterThan(tester.getRect(find.text('햄스터 보기')).bottom),
        );
      },
    );

    testWidgets('the switch turns remarks off and on, and is remembered', (
      tester,
    ) async {
      final prefs = MemoryMascotPrefs();
      await tester.pumpAtSize(my(prefs: prefs), TestScreenSizes.phone);
      await tester.ensureVisible(chatSwitch);
      await tester.pump();

      await tester.tap(chatSwitch);
      await tester.pumpAndSettle();
      expect(prefs.chatty, isFalse);
      expect(prefs.hidden, isFalse);
      expect(tester.widget<Switch>(chatSwitch).value, isFalse);

      // The row itself works like the switch.
      await tester.tap(find.text('햄스터 한마디'));
      await tester.pumpAndSettle();
      expect(prefs.chatty, isTrue);
      expect(tester.widget<Switch>(chatSwitch).value, isTrue);
    });

    testWidgets('shows it off when remarks were turned off earlier', (
      tester,
    ) async {
      await tester.pumpAtSize(
        my(prefs: MemoryMascotPrefs(chatty: false)),
        TestScreenSizes.phone,
      );
      expect(tester.widget<Switch>(chatSwitch).value, isFalse);
    });

    testWidgets('is gone while the mascot itself is off', (tester) async {
      await tester.pumpAtSize(my(), TestScreenSizes.phone);
      final mascotSwitch = find.byKey(MyScreen.mascotSwitchKey);
      await tester.ensureVisible(mascotSwitch);
      await tester.pump();
      await tester.tap(mascotSwitch);
      await tester.pumpAndSettle();
      expect(find.text('햄스터 한마디'), findsNothing);

      await tester.tap(mascotSwitch);
      await tester.pumpAndSettle();
      expect(find.text('햄스터 한마디'), findsOneWidget);
    });

    testWidgets('and where the mascot cannot be drawn', (tester) async {
      await tester.pumpAtSize(my(withMascot: false), TestScreenSizes.phone);
      expect(find.text('이름 수정'), findsOneWidget);
      expect(find.text('햄스터 한마디'), findsNothing);
    });
  });
}
