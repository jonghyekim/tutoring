import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tutoring/core/router/app_routes.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/features/auth/presentation/controllers/auth_providers.dart';
import 'package:tutoring/features/quizzes/presentation/controllers/quiz_session_controller.dart';
import 'package:tutoring/features/quizzes/presentation/widgets/quiz_question_card.dart';

class QuickCheckSolver extends ConsumerWidget {
  const QuickCheckSolver({
    super.key,
    required this.classId,
    required this.quizId,
    required this.questionId,
    required this.noteId,
  });

  final String classId;
  final String quizId;
  final String questionId;
  final String noteId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).asData?.value;
    if (user == null) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.coral),
      );
    }
    final args = (
      userId: user.uid,
      classId: classId,
      quizId: quizId,
      questionId: questionId,
      noteId: noteId,
    );
    final provider = quizSessionControllerProvider(args);
    final session = ref.watch(provider);
    final controller = ref.read(provider.notifier);
    if (session.isLoading) {
      return const LinearProgressIndicator(
        minHeight: 2,
        color: AppColors.coral,
      );
    }
    if (session.currentQuestion == null) {
      return Text(
        session.errorMessage ?? 'Quick Check를 불러오지 못했어요.',
        style: const TextStyle(color: AppColors.textSecondary),
      );
    }
    final question = session.currentQuestion!;
    final relatedNoteId = question.relatedNoteId;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        QuizQuestionCard(
          question: question,
          selectedAnswer: session.selectedAnswer,
          isAnswerChecked: session.isAnswerChecked,
          isSubmitting: session.isSubmitting,
          isResultSaved: session.isComplete,
          onSelectAnswer: controller.selectAnswer,
          onCheckAnswer: controller.checkAnswer,
          onNext: controller.next,
          nextLabel: '결과 저장',
          showQuestionLabel: false,
          onRelatedNote: relatedNoteId == null || relatedNoteId.isEmpty
              ? null
              : () => context.push(
                    AppRoutes.noteReader(
                      classId,
                      relatedNoteId,
                      targetBlockId: question.relatedBlockId,
                    ),
                  ),
        ),
        if (session.errorMessage != null) ...[
          const SizedBox(height: 10),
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
    );
  }
}
