import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:tutoring/core/router/app_routes.dart';
import 'package:tutoring/features/auth/domain/entities/user_role.dart';
import 'package:tutoring/features/home/presentation/controllers/home_summary.dart';
import 'package:tutoring/features/quizzes/data/dtos/quiz_dto.dart';
import 'package:tutoring/features/quizzes/domain/entities/quiz_question.dart';
import 'package:tutoring/features/quizzes/domain/entities/quiz_status.dart';
import 'package:tutoring/features/quizzes/domain/entities/study_quiz.dart';
import 'package:tutoring/features/quizzes/domain/repositories/quiz_repository.dart';
import 'package:tutoring/features/quizzes/presentation/controllers/quiz_due.dart';
import 'package:tutoring/features/quizzes/presentation/controllers/quiz_editor_controller.dart';
import 'package:tutoring/features/quizzes/presentation/screens/tutee_quiz_list_screen.dart';
import 'package:tutoring/features/quizzes/presentation/screens/tutor_quiz_editor_screen.dart';
import 'package:tutoring/features/quizzes/presentation/screens/tutor_quiz_list_screen.dart';

import 'helpers/fake_repositories.dart';
import 'helpers/screen_sizes.dart';

/// Friday 25 December 2026, 09:00.
final _now = DateTime(2026, 12, 25, 9);

List<Override> get _clock => [homeClockProvider.overrideWithValue(() => _now)];

DateTime _due(int month, int day) => DateTime(2026, month, day, 23, 59, 59);

void main() {
  group('deadline helpers', () {
    test('endOfDay is the last second of the day', () {
      expect(endOfDay(DateTime(2026, 12, 28, 10, 30)), _due(12, 28));
      expect(endOfDay(DateTime(2026, 12, 28)), _due(12, 28));
    });

    test('daysUntilDue counts calendar days, not 24-hour spans', () {
      expect(daysUntilDue(_due(12, 28), _now), 3);
      expect(daysUntilDue(_due(12, 25), _now), 0);
      expect(daysUntilDue(_due(12, 24), _now), -1);
      // Two minutes apart but on different days.
      expect(
        daysUntilDue(
          DateTime(2026, 12, 26, 0, 1),
          DateTime(2026, 12, 25, 23, 59),
        ),
        1,
      );
      expect(daysUntilDue(DateTime(2027, 1, 1, 23, 59, 59), _now), 7);
    });

    test('labels', () {
      expect(dueDateLabel(_due(12, 28)), '12월 28일 (월) 마감');
      expect(dueCountdownLabel(_due(12, 28), _now), 'D-3');
      expect(dueCountdownLabel(_due(12, 26), _now), 'D-1');
      expect(dueCountdownLabel(_due(12, 25), _now), '오늘 마감');
      expect(dueCountdownLabel(_due(12, 24), _now), '마감 지남');
    });
  });

  group('quiz model', () {
    test('the deadline is written as a timestamp, or null', () {
      final withDeadline = QuizDto.fromDomain(
        sampleQuiz(id: 'quiz-1', dueAt: _due(12, 28)),
      );
      expect(
        withDeadline.toFirestore()['dueAt'],
        Timestamp.fromDate(_due(12, 28)),
      );
      expect(withDeadline.toDomain().dueAt, _due(12, 28));

      final without = QuizDto.fromDomain(sampleQuiz(id: 'quiz-2'));
      expect(without.toFirestore().containsKey('dueAt'), isTrue);
      expect(without.toFirestore()['dueAt'], isNull);
      expect(without.toDomain().dueAt, isNull);
    });

    test('copyWith keeps, replaces and clears the deadline', () {
      final quiz = sampleQuiz(id: 'quiz-1', dueAt: _due(12, 28));
      expect(quiz.copyWith(title: '새 제목').dueAt, _due(12, 28));
      expect(quiz.copyWith(dueAt: _due(12, 30)).dueAt, _due(12, 30));
      expect(quiz.copyWith(clearDueAt: true).dueAt, isNull);
    });
  });

  group('QuizEditorController', () {
    test('a picked day is saved as the end of that day', () async {
      final repository = _RecordingQuizRepository();
      final controller = QuizEditorController(
        repository: repository,
        args: (classId: 'class-1', userId: 'tutor-1', quizId: null),
      );
      addTearDown(controller.dispose);

      controller.setTitle('Dictionary Quiz');
      expect(controller.state.dueAt, isNull);

      controller.setDueDate(DateTime(2026, 12, 28));
      expect(controller.state.dueAt, _due(12, 28));
      expect(controller.state.isDirty, isTrue);

      await controller.save();
      expect(repository.saved?.dueAt, _due(12, 28));
      expect(controller.state.isDirty, isFalse);

      controller.setDueDate(null);
      expect(controller.state.dueAt, isNull);
      await controller.save();
      expect(repository.saved?.dueAt, isNull);
    });

    test('an existing deadline is loaded and survives a save', () async {
      final repository =
          _RecordingQuizRepository()
            ..saved = sampleQuiz(
              id: 'quiz-1',
              status: QuizStatus.draft,
              dueAt: _due(12, 28),
            );
      final controller = QuizEditorController(
        repository: repository,
        args: (classId: 'class-1', userId: 'tutor-1', quizId: 'quiz-1'),
      );
      addTearDown(controller.dispose);
      for (var i = 0; i < 20 && controller.state.isLoading; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }

      expect(controller.state.dueAt, _due(12, 28));
      controller.setTitle('제목만 수정');
      await controller.save();
      expect(repository.saved?.dueAt, _due(12, 28));
    });
  });

  group('quiz editor screen', () {
    // Saving a new quiz replaces the route with its edit route, so the
    // screen needs a router.
    Widget editor(FakeQuizRepository repository) => buildSignedInApp(
      router: GoRouter(
        initialLocation: AppRoutes.newTutorQuiz('class-1'),
        routes: [
          GoRoute(
            path: AppRoutes.newTutorQuizPath,
            builder: (_, _) => const TutorQuizEditorScreen(classId: 'class-1'),
          ),
          GoRoute(
            path: AppRoutes.editTutorQuizPath,
            builder:
                (_, state) => TutorQuizEditorScreen(
                  classId: 'class-1',
                  quizId: state.pathParameters['quizId'],
                ),
          ),
        ],
      ),
      user: tutorUser,
      role: UserRole.tutor,
      quizRepository: repository,
      extraOverrides: _clock,
    );

    for (final size in TestScreenSizes.all) {
      testWidgets(
        'picking, saving and clearing the deadline · ${size.width.toInt()}',
        (tester) async {
          final repository = FakeQuizRepository(const []);
          await tester.pumpAtSize(editor(repository), size);
          expect(tester.takeException(), isNull);

          expect(find.text('마감일'), findsOneWidget);
          expect(find.text('없음'), findsOneWidget);

          await tester.tap(find.byKey(TutorQuizEditorScreen.dueDateFieldKey));
          await tester.pumpAndSettle();
          // The dialog is in Korean although the app declares no locale.
          expect(find.text('마감일 선택'), findsOneWidget);
          expect(find.text('2026년 12월'), findsOneWidget);
          expect(find.text('취소'), findsOneWidget);

          await tester.tap(find.text('28'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('확인'));
          await tester.pumpAndSettle();

          expect(find.text('12월 28일 (월)까지'), findsOneWidget);
          expect(find.text('없음'), findsNothing);
          expect(tester.takeException(), isNull);

          await tester.enterText(find.byType(TextField).first, 'Dictionary');
          await tester.tap(find.text('초안 저장'));
          await tester.pumpAndSettle();
          expect(repository.savedQuiz?.dueAt, _due(12, 28));
          // The saved quiz reopens on its edit route with the deadline.
          expect(find.text('12월 28일 (월)까지'), findsOneWidget);

          await tester.tap(
            find.byTooltip(TutorQuizEditorScreen.dueDateClearTooltip),
          );
          await tester.pump();
          expect(find.text('없음'), findsOneWidget);
          // Wait out the "저장했어요" snack bar that covers the bottom bar.
          await tester.pump(const Duration(seconds: 5));
          await tester.pumpAndSettle();
          await tester.tap(find.text('초안 저장'));
          await tester.pumpAndSettle();
          expect(repository.savedQuiz?.dueAt, isNull);
        },
      );
    }

    testWidgets('cancelling the dialog keeps the deadline as it was', (
      tester,
    ) async {
      await tester.pumpAtSize(
        editor(FakeQuizRepository(const [])),
        TestScreenSizes.phone,
      );

      await tester.tap(find.byKey(TutorQuizEditorScreen.dueDateFieldKey));
      await tester.pumpAndSettle();
      await tester.tap(find.text('28'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();

      expect(find.text('없음'), findsOneWidget);
    });
  });

  group('quiz lists', () {
    List<StudyQuiz> quizzes() => [
      sampleQuiz(id: 'quiz-soon', title: '3일 남은 퀴즈', dueAt: _due(12, 28)),
      sampleQuiz(id: 'quiz-today', title: '오늘 마감 퀴즈', dueAt: _due(12, 25)),
      sampleQuiz(id: 'quiz-late', title: '지난 퀴즈', dueAt: _due(12, 20)),
      sampleQuiz(id: 'quiz-open', title: '마감 없는 퀴즈'),
    ];

    testAtScreenSizes(
      'students see each deadline and how close it is',
      () => buildSignedInApp(
        home: const TuteeQuizListScreen(classId: 'class-1'),
        user: tuteeUser,
        quizzes: quizzes(),
        attempts: const [],
        extraOverrides: _clock,
      ),
      sizes: TestScreenSizes.allWithNarrowTablet,
      verify: (tester, size) async {
        expect(find.text('12월 28일 (월) 마감 · D-3'), findsOneWidget);
        expect(find.text('12월 25일 (금) 마감 · 오늘 마감'), findsOneWidget);
        expect(find.text('12월 20일 (일) 마감 · 마감 지남'), findsOneWidget);
        // Three deadlines, three calendar icons; the open quiz has none.
        expect(find.byIcon(Icons.event_outlined), findsNWidgets(3));
        // A passed deadline does not lock the quiz.
        expect(find.text('시작하기'), findsNWidgets(4));
      },
    );

    testAtScreenSizes(
      'the tutor list names the deadline next to the status',
      () => buildSignedInApp(
        home: const TutorQuizListScreen(classId: 'class-1'),
        user: tutorUser,
        role: UserRole.tutor,
        quizzes: quizzes(),
        extraOverrides: _clock,
      ),
      sizes: TestScreenSizes.allWithNarrowTablet,
      verify: (tester, size) async {
        expect(find.text('12월 28일 (월) 마감'), findsOneWidget);
        expect(find.text('12월 25일 (금) 마감'), findsOneWidget);
        expect(find.text('12월 20일 (일) 마감'), findsOneWidget);
        // Four quizzes, three deadlines.
        expect(find.text('4문제'), findsNWidgets(4));
        expect(find.textContaining(') 마감'), findsNWidgets(3));
      },
    );
  });
}

/// Keeps the last saved quiz and hands it back on load.
class _RecordingQuizRepository implements QuizRepository {
  StudyQuiz? saved;

  @override
  Future<String> saveQuiz({
    required StudyQuiz quiz,
    required List<QuizQuestion> questions,
  }) async {
    saved = quiz;
    return 'quiz-1';
  }

  @override
  Future<StudyQuiz?> getQuiz(String classId, String quizId) async => saved;

  @override
  Future<List<QuizQuestion>> getQuestions(
    String classId,
    String quizId,
  ) async => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}
