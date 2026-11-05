import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tutoring/core/router/app_routes.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/features/auth/presentation/controllers/auth_providers.dart';
import 'package:tutoring/features/quizzes/presentation/controllers/quiz_session_controller.dart';
import 'package:tutoring/features/quizzes/presentation/widgets/quiz_question_card.dart';

class QuizSolveScreen extends ConsumerWidget {
  const QuizSolveScreen({
    super.key,
    required this.classId,
    required this.quizId,
  });

  final String classId;
  final String quizId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).asData?.value;
    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final args = (
      userId: user.uid,
      classId: classId,
      quizId: quizId,
      questionId: null,
      noteId: null,
    );
    final provider = quizSessionControllerProvider(args);
    final session = ref.watch(provider);
    final controller = ref.read(provider.notifier);
    final completionTarget = _relatedNote(session);
    final currentTarget = _currentRelatedNote(session);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          onPressed: () => _close(context, session),
          icon: const Icon(Icons.close),
        ),
        title: Text(session.quiz?.title ?? '퀴즈'),
      ),
      body: session.isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.coral),
            )
          : session.errorMessage != null && session.questions.isEmpty
              ? _LoadError(
                  message: session.errorMessage!,
                  onExit: () => context.pop(),
                )
              : session.isComplete
                  ? _Completion(
                      correctCount: session.correctCount,
                      totalQuestions: session.questions.length,
                      onList: () => context.go(AppRoutes.tuteeQuizzes(classId)),
                      onRelatedNote: completionTarget == null
                          ? null
                          : () => context.push(
                                AppRoutes.noteReader(
                                  classId,
                                  completionTarget.noteId,
                                  targetBlockId: completionTarget.blockId,
                                ),
                              ),
                    )
                  : _QuestionPage(
                      session: session,
                      controller: controller,
                      onRelatedNote: currentTarget == null
                          ? null
                          : () => context.push(
                                AppRoutes.noteReader(
                                  classId,
                                  currentTarget.noteId,
                                  targetBlockId: currentTarget.blockId,
                                ),
                              ),
                    ),
    );
  }

  _RelatedNoteTarget? _currentRelatedNote(QuizSessionState session) {
    final question = session.currentQuestion;
    final noteId = question?.relatedNoteId;
    if (question == null || noteId == null || noteId.isEmpty) return null;
    return (noteId: noteId, blockId: question.relatedBlockId);
  }

  _RelatedNoteTarget? _relatedNote(QuizSessionState session) {
    for (final question in session.questions) {
      final noteId = question.relatedNoteId;
      if (noteId != null && noteId.isNotEmpty) {
        return (noteId: noteId, blockId: question.relatedBlockId);
      }
    }
    return null;
  }

  Future<void> _close(BuildContext context, QuizSessionState session) async {
    if (session.answers.isEmpty || session.isComplete) {
      context.pop();
      return;
    }
    final close = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('퀴즈를 나갈까요?'),
        content: const Text('아직 완료하지 않은 풀이 내용은 저장되지 않아요.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('계속 풀기'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('나가기'),
          ),
        ],
      ),
    );
    if (close == true && context.mounted) context.pop();
  }
}

typedef _RelatedNoteTarget = ({String noteId, String? blockId});

class _QuestionPage extends StatelessWidget {
  const _QuestionPage({
    required this.session,
    required this.controller,
    required this.onRelatedNote,
  });

  final QuizSessionState session;
  final QuizSessionController controller;
  final VoidCallback? onRelatedNote;

  @override
  Widget build(BuildContext context) {
    final question = session.currentQuestion!;
    final isLast = session.currentQuestionIndex == session.questions.length - 1;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 80),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    '${session.currentQuestionIndex + 1} / ${session.questions.length}',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: LinearProgressIndicator(
                      value: (session.currentQuestionIndex + 1) /
                          session.questions.length,
                      minHeight: 7,
                      color: AppColors.coral,
                      backgroundColor: AppColors.coralSoft,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 30),
              Container(
                padding: const EdgeInsets.all(26),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: AppColors.border),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: QuizQuestionCard(
                  question: question,
                  selectedAnswer: session.selectedAnswer,
                  isAnswerChecked: session.isAnswerChecked,
                  isSubmitting: session.isSubmitting,
                  isResultSaved: false,
                  onSelectAnswer: controller.selectAnswer,
                  onCheckAnswer: controller.checkAnswer,
                  onNext: controller.next,
                  nextLabel: isLast ? '퀴즈 완료' : '다음 문제',
                  onRelatedNote: onRelatedNote,
                ),
              ),
              if (session.errorMessage != null) ...[
                const SizedBox(height: 12),
                Text(
                  session.errorMessage!,
                  style: const TextStyle(color: AppColors.coralDark),
                ),
                TextButton(
                  onPressed: controller.retrySubmit,
                  child: const Text('결과 저장 다시 시도'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Completion extends StatelessWidget {
  const _Completion({
    required this.correctCount,
    required this.totalQuestions,
    required this.onList,
    required this.onRelatedNote,
  });

  final int correctCount;
  final int totalQuestions;
  final VoidCallback onList;
  final VoidCallback? onRelatedNote;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircleAvatar(
              radius: 34,
              backgroundColor: AppColors.sage,
              child: Icon(
                Icons.check,
                size: 34,
                color: AppColors.sageDark,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              '퀴즈를 완료했어요.',
              style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            Text(
              '$totalQuestions문제 중 $correctCount문제를 이해했어요.',
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 26),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onList,
                child: const Text('퀴즈 목록으로'),
              ),
            ),
            if (onRelatedNote != null) ...[
              const SizedBox(height: 9),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: onRelatedNote,
                  child: const Text('관련 노트 보기'),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onExit});

  final String message;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(message),
        const SizedBox(height: 12),
        TextButton(onPressed: onExit, child: const Text('목록으로 돌아가기')),
      ],
    ),
  );
}
