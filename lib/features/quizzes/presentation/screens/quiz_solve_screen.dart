import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tutoring/core/router/app_routes.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/core/theme/app_tokens.dart';
import 'package:tutoring/core/widgets/app_page_frame.dart';
import 'package:tutoring/core/widgets/app_responsive_scaffold.dart';
import 'package:tutoring/core/widgets/confetti_overlay.dart';
import 'package:tutoring/core/widgets/primary_button.dart';
import 'package:tutoring/core/widgets/rain_drop_overlay.dart';
import 'package:tutoring/features/auth/presentation/controllers/auth_providers.dart';
import 'package:tutoring/features/home/presentation/controllers/home_summary.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_moment.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_trigger.dart';
import 'package:tutoring/features/mascot/presentation/controllers/mascot_providers.dart';
import 'package:tutoring/features/mascot/presentation/widgets/mascot_corner.dart';
import 'package:tutoring/features/mascot/presentation/widgets/mascot_safe_body.dart';
import 'package:tutoring/features/quizzes/domain/entities/study_quiz.dart';
import 'package:tutoring/features/quizzes/presentation/controllers/quiz_due.dart';
import 'package:tutoring/features/quizzes/presentation/controllers/quiz_session_controller.dart';
import 'package:tutoring/features/quizzes/presentation/widgets/quiz_session_widgets.dart';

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
    // The mascot speaks up the moment the quiz is finished.
    ref.listen(provider.select((session) => session.isComplete), (
      previous,
      isComplete,
    ) {
      if (previous == false && isComplete) {
        ref
            .read(mascotTalkProvider.notifier)
            .notifyFinished(MascotTrigger.quizFinished);
      }
    });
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
        actions: [
          if (showProgress)
            QuizSessionCounter(
              current: session.currentQuestionIndex + 1,
              total: session.questions.length,
            ),
        ],
        bottom:
            showProgress
                ? QuizSessionProgressBar(
                  value:
                      (session.currentQuestionIndex + 1) /
                      session.questions.length,
                )
                : null,
      ),
      bottomBar: _bottomBar(context, session, controller),
      floatingActionButton: session.isComplete ? const MascotCorner() : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.startFloat,
      // While the questions are open the mascot only comes out to cheer
      // at the start.
      corner:
          showProgress
              ? MascotCorner.peek(
                moment: MascotMoment.quizStart,
                due: _dueOf(session.quiz, ref.watch(homeClockProvider)()),
              )
              : null,
      body:
          session.isLoading
              ? const Center(
                child: CircularProgressIndicator(color: AppColors.coral),
              )
              : session.errorMessage != null && session.questions.isEmpty
              ? _LoadError(
                message: session.errorMessage!,
                onExit: () => _leave(context),
              )
              : session.isComplete
              ? MascotSafeBody(
                child: _Completion(
                  correctCount: session.correctCount,
                  totalQuestions: session.questions.length,
                  onList: () => context.go(AppRoutes.tuteeQuizzes(classId)),
                  onReview: () => context.push(AppRoutes.classReview(classId)),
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
                ),
              )
              : QuizSessionQuestionPage(
                classId: classId,
                session: session,
                controller: controller,
              ),
    );
  }

  /// How close the quiz's deadline is, for what the mascot says at the
  /// start. A quiz with a deadline is what the app has for an assignment.
  static MascotDue _dueOf(StudyQuiz? quiz, DateTime now) {
    final dueAt = quiz?.dueAt;
    if (dueAt == null) return MascotDue.none;
    final days = daysUntilDue(dueAt, now);
    if (days > 0) return MascotDue.later;
    return days == 0 ? MascotDue.today : MascotDue.overdue;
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

  void _leave(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.tuteeQuizzes(classId));
    }
  }

  Future<void> _close(BuildContext context, QuizSessionState session) async {
    if (session.answers.isEmpty || session.isComplete) {
      _leave(context);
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
    if (close == true && context.mounted) _leave(context);
  }
}

typedef _RelatedNoteTarget = ({String noteId, String? blockId});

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

class _Completion extends StatefulWidget {
  const _Completion({
    required this.correctCount,
    required this.totalQuestions,
    required this.onList,
    required this.onReview,
    required this.onRelatedNote,
  });

  final int correctCount;
  final int totalQuestions;
  final VoidCallback onList;
  final VoidCallback onReview;
  final VoidCallback? onRelatedNote;

  @override
  State<_Completion> createState() => _CompletionState();
}

class _CompletionState extends State<_Completion> {
  final ConfettiController _confettiController = ConfettiController();
  final RainDropController _rainController = RainDropController();
  int _shakeReplayCount = 0;

  bool get _isPerfect =>
      widget.totalQuestions > 0 &&
      widget.correctCount == widget.totalQuestions;

  /// True when the learner missed half or more of the questions.
  bool get _isFailed =>
      widget.totalQuestions > 0 &&
      (widget.totalQuestions - widget.correctCount) * 2 >=
          widget.totalQuestions;

  @override
  void dispose() {
    _confettiController.dispose();
    _rainController.dispose();
    super.dispose();
  }

  void _replayFailedEffect() {
    setState(() => _shakeReplayCount += 1);
    _rainController.play();
  }

  @override
  Widget build(BuildContext context) {
    final isPerfect = _isPerfect;
    final isFailed = _isFailed;

    final Color badgeBg =
        isPerfect
            ? AppColors.yellow
            : isFailed
            ? const Color(0xFFE8EFF7)
            : AppColors.sage;
    final Color badgeFg =
        isPerfect
            ? AppColors.homeBrown
            : isFailed
            ? const Color(0xFF4F6F92)
            : AppColors.sageDark;
    final IconData badgeIcon =
        isPerfect
            ? Icons.emoji_events_rounded
            : isFailed
            ? Icons.cloudy_snowing
            : Icons.check;

    final Widget badgeCircle = Tooltip(
      message:
          isPerfect
              ? '축하 폭죽 다시 쏘기'
              : isFailed
              ? '효과 다시 보기'
              : '퀴즈 완료',
      child: GestureDetector(
        onTap:
            isPerfect
                ? _confettiController.play
                : isFailed
                ? _replayFailedEffect
                : null,
        child: Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: badgeBg,
            boxShadow:
                isPerfect
                    ? const [
                      BoxShadow(
                        color: Color(0x40EE8A68),
                        blurRadius: 24,
                        spreadRadius: 2,
                      ),
                    ]
                    : isFailed
                    ? const [
                      BoxShadow(
                        color: Color(0x2E6B8FB8),
                        blurRadius: 20,
                        spreadRadius: 1,
                      ),
                    ]
                    : null,
          ),
          child: Icon(
            badgeIcon,
            size: isPerfect || isFailed ? 40 : 34,
            color: badgeFg,
          ),
        ),
      ),
    );

    final Widget animatedBadge =
        isFailed
            ? TweenAnimationBuilder<double>(
              key: ValueKey<int>(_shakeReplayCount),
              tween: Tween<double>(begin: 0.0, end: 1.0),
              duration: const Duration(milliseconds: 680),
              curve: Curves.easeOut,
              builder: (context, t, child) {
                final dx = math.sin(t * math.pi * 5) * (1 - t) * 10.0;
                return Transform.translate(offset: Offset(dx, 0), child: child);
              },
              child: badgeCircle,
            )
            : TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0.4, end: 1.0),
              duration: Duration(milliseconds: isPerfect ? 720 : 380),
              curve: isPerfect ? Curves.elasticOut : Curves.easeOutBack,
              builder:
                  (context, scale, child) =>
                      Transform.scale(scale: scale, child: child),
              child: badgeCircle,
            );

    final String title =
        isPerfect
            ? '완벽해요! 만점이에요!'
            : isFailed
            ? '조금 아쉬워요! 다시 도전해볼까요?'
            : '퀴즈를 완료했어요.';

    final String subtitle =
        isPerfect
            ? '${widget.totalQuestions}문제를 모두 정확히 이해했어요.'
            : isFailed
            ? '${widget.totalQuestions}문제 중 ${widget.correctCount}문제를 이해했어요.\n틀린 문제는 오답 노트에 담아뒀어요.'
            : '${widget.totalQuestions}문제 중 ${widget.correctCount}문제를 이해했어요.';

    return ConfettiOverlay(
      active: isPerfect,
      controller: _confettiController,
      child: RainDropOverlay(
        active: isFailed,
        controller: _rainController,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppLayout.horizontalPadding),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  animatedBadge,
                  if (isPerfect || isFailed) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color:
                            isPerfect
                                ? AppColors.coralSoft
                                : const Color(0xFFE8EFF7),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        isPerfect ? '만점 달성!' : '복습이 필요해요',
                        style: TextStyle(
                          color:
                              isPerfect
                                  ? AppColors.coralDark
                                  : const Color(0xFF4F6F92),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 16,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 26),
                  if (isFailed) ...[
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: widget.onReview,
                        child: const Text('오답 노트 보러가기'),
                      ),
                    ),
                    const SizedBox(height: 9),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: widget.onList,
                        child: const Text('퀴즈 목록으로'),
                      ),
                    ),
                  ] else
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: widget.onList,
                        child: const Text('퀴즈 목록으로'),
                      ),
                    ),
                  if (widget.onRelatedNote != null) ...[
                    const SizedBox(height: 9),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: widget.onRelatedNote,
                        child: const Text('관련 노트 보기'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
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
