import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tutoring/core/router/app_routes.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/core/widgets/app_page_frame.dart';
import 'package:tutoring/features/auth/presentation/controllers/auth_providers.dart';
import 'package:tutoring/features/classes/presentation/controllers/class_providers.dart';
import 'package:tutoring/features/quizzes/domain/entities/quiz_attempt.dart';
import 'package:tutoring/features/quizzes/domain/entities/study_quiz.dart';
import 'package:tutoring/features/quizzes/presentation/controllers/quiz_providers.dart';
import 'package:tutoring/core/widgets/app_responsive_scaffold.dart';
import 'package:tutoring/features/classes/presentation/widgets/class_menu.dart';

class TuteeQuizListScreen extends ConsumerWidget {
  const TuteeQuizListScreen({super.key, required this.classId});

  final String classId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).asData?.value;
    final studyClass = ref.watch(studyClassProvider(classId)).asData?.value;
    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final quizzes = ref.watch(publishedQuizzesProvider(classId));
    final attempts = ref.watch(quizAttemptsProvider(user.uid));
    return AppResponsiveScaffold(
      menu:
          studyClass == null
              ? null
              : StudentClassMenu(
                studyClass: studyClass,
                selected: ClassMenuItem.quizzes,
              ),
      leading: IconButton(
        tooltip: '클래스로 돌아가기',
        onPressed: () => context.pop(),
        icon: const Icon(Icons.arrow_back),
      ),
      title: Text(studyClass?.title ?? '퀴즈'),
      body: quizzes.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.coral),
        ),
        error: (_, _) => _LoadError(
          onRetry: () => ref.invalidate(publishedQuizzesProvider(classId)),
        ),
        data: (items) => attempts.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: AppColors.coral),
          ),
          error: (_, _) => _LoadError(
            onRetry: () => ref.invalidate(quizAttemptsProvider(user.uid)),
          ),
          data: (history) => _QuizList(
            classId: classId,
            quizzes: items,
            attempts: history
                .where((attempt) => attempt.classId == classId)
                .toList(growable: false),
          ),
        ),
      ),
    );
  }
}

class _QuizList extends StatelessWidget {
  const _QuizList({
    required this.classId,
    required this.quizzes,
    required this.attempts,
  });

  final String classId;
  final List<StudyQuiz> quizzes;
  final List<QuizAttempt> attempts;

  @override
  Widget build(BuildContext context) => AppPageBody(
    children: [
      const AppPageHeading(
        title: '퀴즈',
        subtitle: '배운 내용을 확인해보세요.',
      ),
      const SizedBox(height: 24),
      if (quizzes.isEmpty)
        const _EmptyState()
      else
        for (final quiz in quizzes) ...[
          _QuizCard(
            quiz: quiz,
            latestAttempt: _latestAttempt(quiz),
            attemptCount: _attemptsFor(quiz).length,
            onStart: () => context.push(
              AppRoutes.solveQuiz(classId, quiz.id),
            ),
          ),
          const SizedBox(height: 14),
        ],
    ],
  );

  List<QuizAttempt> _attemptsFor(StudyQuiz quiz) => attempts
      .where(
        (attempt) =>
            attempt.quizId == quiz.id &&
            attempt.totalQuestions == quiz.questionCount,
      )
      .toList(growable: false);

  QuizAttempt? _latestAttempt(StudyQuiz quiz) {
    final matches = _attemptsFor(quiz).toList(growable: true);
    if (matches.isEmpty) return null;
    matches.sort((a, b) => b.completedAt.compareTo(a.completedAt));
    return matches.first;
  }
}

class _QuizCard extends StatelessWidget {
  const _QuizCard({
    required this.quiz,
    required this.latestAttempt,
    required this.attemptCount,
    required this.onStart,
  });

  final StudyQuiz quiz;
  final QuizAttempt? latestAttempt;
  final int attemptCount;
  final VoidCallback onStart;

  /// "최근 점수 3/4 · 2번 풀었어요" once attempted; the quiz counts as attempted
  /// only after its last question was completed.
  String get _statusLabel {
    final latest = latestAttempt;
    if (latest == null) return '아직 풀지 않았어요';
    return '최근 점수 ${latest.correctCount}/${latest.totalQuestions} · $attemptCount번 풀었어요';
  }

  Color get _statusColor {
    final latest = latestAttempt;
    if (latest == null) return AppColors.textSecondary;
    return latest.correctCount == latest.totalQuestions
        ? AppColors.sageDark
        : AppColors.coralDark;
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: AppColors.border),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                quiz.title,
                style: const TextStyle(
                  color: AppColors.homeInk,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (quiz.description.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  quiz.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                children: [
                  Text('${quiz.questionCount}문제'),
                  Text(
                    _statusLabel,
                    style: TextStyle(
                      color: _statusColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        FilledButton(
          onPressed: onStart,
          child: Text(latestAttempt == null ? '시작하기' : '다시 풀기'),
        ),
      ],
    ),
  );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 80),
    child: Column(
      children: [
        Icon(Icons.quiz_outlined, size: 40, color: AppColors.textFaint),
        SizedBox(height: 12),
        Text(
          '아직 게시된 퀴즈가 없어요.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
      ],
    ),
  );
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: TextButton(onPressed: onRetry, child: const Text('다시 불러오기')),
  );
}
