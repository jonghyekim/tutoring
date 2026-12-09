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
import 'package:tutoring/features/mascot/domain/entities/mascot_moment.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_trigger.dart';
import 'package:tutoring/features/mascot/presentation/controllers/mascot_providers.dart';
import 'package:tutoring/features/mascot/presentation/widgets/mascot_corner.dart';
import 'package:tutoring/features/mascot/presentation/widgets/mascot_safe_body.dart';
import 'package:tutoring/features/quizzes/presentation/controllers/quiz_session_controller.dart';
import 'package:tutoring/features/quizzes/presentation/widgets/quiz_question_card.dart';
import 'package:tutoring/features/quizzes/presentation/widgets/quiz_session_widgets.dart';

/// 12_Review_Retry: solve the given review items again. A correct answer
/// marks the item reviewed; a miss keeps it pending and counts up.
class ReviewSessionScreen extends ConsumerWidget {
  const ReviewSessionScreen({
    super.key,
    required this.classId,
    required this.reviewIds,
  });

  final String classId;
  final List<String> reviewIds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).asData?.value;
    if (user == null) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(child: CircularProgressIndicator(color: AppColors.coral)),
      );
    }
    if (reviewIds.isEmpty) {
      return AppResponsiveScaffold(
        leading: _BackButton(onPressed: () => _leave(context)),
        title: const Text('복습'),
        body: _Notice(
          icon: Icons.check_circle_outline,
          title: '복습할 문제가 없어요.',
          message: '복습 목록에서 다시 확인할 문제를 골라주세요.',
          actionLabel: '복습 목록으로',
          onAction: () => _leave(context),
        ),
      );
    }

    final args = (
      userId: user.uid,
      classId: classId,
      reviewIds: reviewIds.join(','),
    );
    final provider = reviewSessionControllerProvider(args);
    final session = ref.watch(provider);
    final controller = ref.read(provider.notifier);
    // The mascot speaks up the moment the retry is finished.
    ref.listen(provider.select((session) => session.isComplete), (
      previous,
      isComplete,
    ) {
      if (previous == false && isComplete) {
        ref
            .read(mascotTalkProvider.notifier)
            .notifyFinished(MascotTrigger.reviewFinished);
      }
    });
    final showProgress =
        !session.isLoading && !session.isComplete && session.questions.isNotEmpty;

    return AppResponsiveScaffold(
      appBar: AppTopBar(
        leading: _BackButton(onPressed: () => _close(context, session)),
        title: const Text('복습'),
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
      bottomBar: _bottomBar(session, controller),
      floatingActionButton: session.isComplete ? const MascotCorner() : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.startFloat,
      // While the questions are open the mascot only comes out to cheer
      // at the start.
      corner:
          showProgress
              ? const MascotCorner.peek(moment: MascotMoment.reviewStart)
              : null,
      body:
          session.isLoading
              ? const Center(
                child: CircularProgressIndicator(color: AppColors.coral),
              )
              : session.errorMessage != null && session.questions.isEmpty
              ? _Notice(
                icon: Icons.cloud_off_outlined,
                title: session.errorMessage!,
                message: '문제가 삭제되었거나 비공개로 바뀌었을 수 있어요.',
                actionLabel: '복습 목록으로',
                onAction: () => _leave(context),
              )
              : session.isComplete
              ? MascotSafeBody(
                child: _Summary(
                  total: session.questions.length,
                  recovered: session.correctCount,
                  onList: () => _leave(context),
                ),
              )
              : QuizSessionQuestionPage(
                classId: classId,
                session: session,
                controller: controller,
                mode: QuizSessionMode.review,
              ),
    );
  }

  Widget? _bottomBar(QuizSessionState session, QuizSessionController controller) {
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
    return PrimaryButton(
      label: isLast ? '결과 보기' : '다음 복습',
      icon: Icons.arrow_forward,
      height: 56,
      isLoading: session.isSubmitting,
      onPressed: controller.next,
    );
  }

  /// Back to the review list; the list stream already reflects any status
  /// change made during the session.
  void _leave(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.classReview(classId));
    }
  }

  Future<void> _close(BuildContext context, QuizSessionState session) async {
    if (session.answers.isEmpty || session.isComplete) {
      _leave(context);
      return;
    }
    final leave = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('복습을 그만둘까요?'),
            content: const Text(
              '이미 푼 문제의 상태는 저장돼요. 남은 문제는 복습 목록에 그대로 있어요.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('계속 풀기'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('그만두기'),
              ),
            ],
          ),
    );
    if (leave == true && context.mounted) _leave(context);
  }
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: '돌아가기',
    onPressed: onPressed,
    icon: const Icon(Icons.arrow_back),
  );
}

/// End-of-session summary before returning to the list.
class _Summary extends StatefulWidget {
  const _Summary({
    required this.total,
    required this.recovered,
    required this.onList,
  });

  final int total;
  final int recovered;
  final VoidCallback onList;

  @override
  State<_Summary> createState() => _SummaryState();
}

class _SummaryState extends State<_Summary> {
  final ConfettiController _confettiController = ConfettiController();
  final RainDropController _rainController = RainDropController();
  int _shakeReplayCount = 0;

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
    final remaining = widget.total - widget.recovered;
    final isPerfect = widget.total > 0 && remaining == 0;
    final isFailed = widget.total > 0 && remaining * 2 >= widget.total;

    final Widget avatar = GestureDetector(
      onTap:
          isPerfect
              ? _confettiController.play
              : isFailed
              ? _replayFailedEffect
              : null,
      child: CircleAvatar(
        radius: 36,
        backgroundColor:
            isPerfect
                ? AppColors.yellow
                : isFailed
                ? const Color(0xFFE8EFF7)
                : AppColors.coralSoft,
        child: Icon(
          isPerfect
              ? Icons.emoji_events_rounded
              : isFailed
              ? Icons.cloudy_snowing
              : Icons.replay,
          size: 36,
          color:
              isPerfect
                  ? AppColors.homeBrown
                  : isFailed
                  ? const Color(0xFF4F6F92)
                  : AppColors.coralDark,
        ),
      ),
    );

    final Widget animatedAvatar =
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
              child: avatar,
            )
            : TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0.4, end: 1.0),
              duration: Duration(milliseconds: isPerfect ? 720 : 380),
              curve: isPerfect ? Curves.elasticOut : Curves.easeOutBack,
              builder:
                  (context, scale, child) =>
                      Transform.scale(scale: scale, child: child),
              child: avatar,
            );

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
                  animatedAvatar,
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
                                ? AppColors.sage
                                : const Color(0xFFE8EFF7),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        isPerfect ? '모든 오답 복구 완료!' : '한 번 더 복습해봐요',
                        style: TextStyle(
                          color:
                              isPerfect
                                  ? AppColors.homeSageDark
                                  : const Color(0xFF4F6F92),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  const Text(
                    '복습을 마쳤어요.',
                    style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${widget.total}문제 중 ${widget.recovered}문제를 다시 확인했어요.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 16,
                    ),
                  ),
                  if (remaining > 0) ...[
                    const SizedBox(height: 6),
                    Text(
                      '$remaining문제는 복습 목록에 남아 있어요.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.coralDark,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 26),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: widget.onList,
                      child: const Text('복습 목록으로'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 36, color: AppColors.textFaint),
          const SizedBox(height: AppSpacing.sm),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.homeInk,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton(onPressed: onAction, child: Text(actionLabel)),
        ],
      ),
    ),
  );
}
