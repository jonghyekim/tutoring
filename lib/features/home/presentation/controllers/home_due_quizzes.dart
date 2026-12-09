import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tutoring/features/classes/presentation/controllers/class_providers.dart';
import 'package:tutoring/features/classes/presentation/controllers/student_progress.dart';
import 'package:tutoring/features/home/presentation/controllers/home_summary.dart';
import 'package:tutoring/features/quizzes/domain/entities/quiz_attempt.dart';
import 'package:tutoring/features/quizzes/domain/entities/study_quiz.dart';
import 'package:tutoring/features/quizzes/presentation/controllers/quiz_due.dart';
import 'package:tutoring/features/quizzes/presentation/controllers/quiz_providers.dart';

/// Days until the nearest deadline among the [quizzes] the learner has not
/// finished, seen from [now]: 0 is today, 1 tomorrow. Null when none is due
/// within [within] days. A deadline that has passed does not count.
int? daysToNearestDeadline(
  List<StudyQuiz> quizzes,
  List<QuizAttempt> attempts,
  DateTime now, {
  int within = 1,
}) {
  int? nearest;
  for (final quiz in unsolvedQuizzes(quizzes, attempts)) {
    final dueAt = quiz.dueAt;
    if (dueAt == null) continue;
    final days = daysUntilDue(dueAt, now);
    if (days < 0 || days > within) continue;
    if (nearest == null || days < nearest) nearest = days;
  }
  return nearest;
}

/// The same over every class the user studies in: 0 when an unfinished quiz
/// is due today, 1 when tomorrow, null otherwise or while still loading.
/// Classes the user tutors are left out; their quizzes are not the user's
/// to solve. It reads each class's published quizzes, so watch it only
/// where the answer is used.
final homeNearestDeadlineProvider = Provider.autoDispose.family<int?, String>((
  ref,
  userId,
) {
  final classes = ref.watch(myClassesProvider(userId)).asData?.value;
  final attempts = ref.watch(quizAttemptsProvider(userId)).asData?.value;
  if (classes == null || attempts == null) return null;
  final now = ref.watch(homeClockProvider)();
  int? nearest;
  for (final studyClass in classes) {
    if (studyClass.tutorId == userId) continue;
    final quizzes =
        ref.watch(publishedQuizzesProvider(studyClass.id)).asData?.value;
    if (quizzes == null) continue;
    final days = daysToNearestDeadline(
      quizzes,
      attempts
          .where((attempt) => attempt.classId == studyClass.id)
          .toList(growable: false),
      now,
    );
    if (days != null && (nearest == null || days < nearest)) nearest = days;
  }
  return nearest;
});
