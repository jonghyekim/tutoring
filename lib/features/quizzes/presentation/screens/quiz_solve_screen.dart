import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tutoring/core/router/app_routes.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/core/theme/app_tokens.dart';
import 'package:tutoring/core/widgets/app_page_frame.dart';
import 'package:tutoring/core/widgets/app_responsive_scaffold.dart';
import 'package:tutoring/core/widgets/primary_button.dart';
import 'package:tutoring/features/auth/presentation/controllers/auth_providers.dart';
import 'package:tutoring/features/classes/presentation/controllers/class_providers.dart';
import 'package:tutoring/features/notes/presentation/controllers/note_providers.dart';
import 'package:tutoring/features/quizzes/presentation/controllers/quiz_session_controller.dart';
import 'package:tutoring/features/quizzes/presentation/widgets/quiz_question_card.dart';

/// 08_Quiz_Solve / 09_Quiz_Feedback. Focus mode: no class menu, the step
/// counter and progress bar live in the top bar, actions in the bottom bar.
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
    final studyClass = ref.watch(studyClassProvider(classId)).asData?.value;
    final completionTarget = _relatedNote(session);
    final showProgress =
        !session.isLoading && !session.isComplete && session.questions.isNotEmpty;

    return AppResponsiveScaffold(
      appBar: AppTopBar(
        leading: IconButton(
          tooltip: '나가기',
          onPressed: () => _close(context, session),
          icon: const Icon(Icons.arrow_back),
        ),
        title: _QuizTitle(
          title: session.quiz?.title ?? '퀴즈',
          classTitle: studyClass?.title,
        ),
        actions: [
          if (showProgress)
            Text(
              '${session.currentQuestionIndex + 1} / ${session.questions.length}',
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
        bottom:
            showProgress
                ? _QuizProgressBar(
                  value:
                      (session.currentQuestionIndex + 1) /
                      session.questions.length,
                )
                : null,
      ),
      bottomBar: _bottomBar(context, session, controller),
      body:
          session.isLoading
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
                onRelatedNote:
                    completionTarget == null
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
                classId: classId,
                session: session,
                controller: controller,
              ),
    );
  }

  /// Before checking: [정답 확인]. After: [오답 노트] + [다음 문제 →].
  Widget? _bottomBar(
    BuildContext context,
    QuizSessionState session,
    QuizSessionController controller,
  ) {
    if (session.isLoading ||
        session.isComplete ||
        session.currentQuestion == null) {
      return null;
    }
    if (!session.isAnswerChecked) {
      return PrimaryButton(
        label: '정답 확인',
        height: 56,
        onPressed:
            session.selectedAnswer == null ? null : controller.checkAnswer,
      );
    }
    final isLast =
        session.currentQuestionIndex == session.questions.length - 1;
    return Row(
      children: [
        _ReviewNoteButton(
          iconOnly: context.screenType == ScreenType.mobile,
          onPressed: () => context.push(AppRoutes.classReview(classId)),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: PrimaryButton(
            label: isLast ? '퀴즈 완료' : '다음 문제',
            icon: Icons.arrow_forward,
            height: 56,
            isLoading: session.isSubmitting,
            onPressed: controller.next,
          ),
        ),
      ],
    );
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
      builder:
          (context) => AlertDialog(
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

const _digitKeys = [
  LogicalKeyboardKey.digit1,
  LogicalKeyboardKey.digit2,
  LogicalKeyboardKey.digit3,
  LogicalKeyboardKey.digit4,
];
const _numpadKeys = [
  LogicalKeyboardKey.numpad1,
  LogicalKeyboardKey.numpad2,
  LogicalKeyboardKey.numpad3,
  LogicalKeyboardKey.numpad4,
];

/// One question with keyboard shortcuts: 1–4 select, Enter checks or moves on.
class _QuestionPage extends ConsumerWidget {
  const _QuestionPage({
    required this.classId,
    required this.session,
    required this.controller,
  });

  final String classId;
  final QuizSessionState session;
  final QuizSessionController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final question = session.currentQuestion!;
    final relatedNoteId = question.relatedNoteId;
    final String? noteId =
        relatedNoteId == null || relatedNoteId.isEmpty ? null : relatedNoteId;
    final relatedNoteTitle =
        noteId == null
            ? null
            : ref
                .watch(noteProvider((classId: classId, noteId: noteId)))
                .asData
                ?.value
                ?.title;

    void advance() {
      if (session.isAnswerChecked) {
        controller.next();
      } else {
        controller.checkAnswer();
      }
    }

    final bindings = <ShortcutActivator, VoidCallback>{
      for (
        var index = 0;
        index < question.options.length && index < _digitKeys.length;
        index++
      ) ...{
        SingleActivator(_digitKeys[index]): () => controller.selectAnswer(index),
        SingleActivator(_numpadKeys[index]):
            () => controller.selectAnswer(index),
      },
      const SingleActivator(LogicalKeyboardKey.enter): advance,
      const SingleActivator(LogicalKeyboardKey.numpadEnter): advance,
    };

    return CallbackShortcuts(
      bindings: bindings,
      child: Focus(
        autofocus: true,
        child: AppPageBody(
          bottom: 32,
          children: [
            QuizQuestionCard(
              question: question,
              selectedAnswer: session.selectedAnswer,
              isAnswerChecked: session.isAnswerChecked,
              onSelectAnswer: controller.selectAnswer,
              questionNumber: session.currentQuestionIndex + 1,
              isReviewSaved: session.isReviewSaved,
          isReviewSaveFailed: session.isReviewSaveFailed,
              relatedNoteTitle: relatedNoteTitle,
              onRelatedNote:
                  noteId == null
                      ? null
                      : () => context.push(
                        AppRoutes.noteReader(
                          classId,
                          noteId,
                          targetBlockId: question.relatedBlockId,
                        ),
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
    );
  }
}

/// Quiz title plus the class name as a chip (hidden on mobile).
class _QuizTitle extends StatelessWidget {
  const _QuizTitle({required this.title, required this.classTitle});

  final String title;
  final String? classTitle;

  @override
  Widget build(BuildContext context) {
    final chip = classTitle;
    final showChip =
        chip != null &&
        chip.isNotEmpty &&
        context.screenType != ScreenType.mobile;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        if (showChip) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.noteHighlight,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              chip,
              style: const TextStyle(
                color: AppColors.homeMuted,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _QuizProgressBar extends StatelessWidget implements PreferredSizeWidget {
  const _QuizProgressBar({required this.value});

  final double value;

  @override
  Size get preferredSize => const Size.fromHeight(4);

  @override
  Widget build(BuildContext context) => LinearProgressIndicator(
    value: value,
    minHeight: 4,
    color: AppColors.coral,
    backgroundColor: AppColors.coralSoft,
  );
}

/// White outlined "오답 노트" button; icon only on mobile.
class _ReviewNoteButton extends StatelessWidget {
  const _ReviewNoteButton({required this.iconOnly, required this.onPressed});

  final bool iconOnly;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final style = OutlinedButton.styleFrom(
      backgroundColor: AppColors.surface,
      foregroundColor: AppColors.homeInk,
      side: const BorderSide(color: AppColors.border),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.field),
      ),
      minimumSize: const Size(56, 56),
      padding: EdgeInsets.symmetric(horizontal: iconOnly ? 0 : 20),
      textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    );
    if (iconOnly) {
      return Tooltip(
        message: '오답 노트',
        child: OutlinedButton(
          onPressed: onPressed,
          style: style,
          child: const Icon(Icons.edit_note, size: 24),
        ),
      );
    }
    return OutlinedButton.icon(
      onPressed: onPressed,
      style: style,
      icon: const Icon(Icons.edit_note, size: 20),
      label: const Text('오답 노트'),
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
      padding: const EdgeInsets.all(AppLayout.horizontalPadding),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircleAvatar(
              radius: 34,
              backgroundColor: AppColors.sage,
              child: Icon(Icons.check, size: 34, color: AppColors.sageDark),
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
