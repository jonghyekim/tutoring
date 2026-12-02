import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/core/theme/app_tokens.dart';
import 'package:tutoring/features/videos/domain/entities/class_video.dart';
import 'package:tutoring/features/videos/domain/entities/video_summary.dart';
import 'package:tutoring/features/videos/presentation/controllers/video_summary_controller.dart';

/// "AI 요약" card under a video. The summary is made on the backend the
/// first time somebody presses the button (Whisper writes down what is said,
/// a language model summarises it) and is shared by the whole class after
/// that, so it may already be there when the page opens.
class VideoSummaryCard extends ConsumerWidget {
  const VideoSummaryCard({super.key, required this.video});

  final ClassVideo video;

  static const requestButtonKey = Key('video-summary-request');
  static const textKey = Key('video-summary-text');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(videoSummaryProvider(video.fileId));
    final summary = state.summary;
    void request() =>
        ref.read(videoSummaryProvider(video.fileId).notifier).request();

    final List<Widget> content;
    if (!video.hasAudio) {
      content = const [_Hint('소리가 없는 영상이라 요약할 수 없어요.')];
    } else if (summary.status == VideoSummaryStatus.done) {
      content = [_SummaryText(summary.text ?? '')];
    } else if (summary.status.isRunning) {
      content = [_Progress(summary: summary)];
    } else {
      final failure =
          state.error ??
          (summary.status == VideoSummaryStatus.failed
              ? summary.message ?? '요약을 만들지 못했어요. 잠시 후 다시 요청해주세요.'
              : null);
      content = [
        if (failure == null)
          const _Hint(
            '영상에서 말한 내용을 AI가 정리해줘요. '
            '처음 요청할 때는 영상 길이에 따라 몇 분 걸릴 수 있어요.',
          )
        else
          Text(
            failure,
            style: const TextStyle(
              color: AppColors.coralDark,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              height: 1.5,
            ),
          ),
        const SizedBox(height: AppSpacing.sm),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            key: requestButtonKey,
            onPressed: state.requesting ? null : request,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.coral,
              foregroundColor: Colors.white,
              disabledBackgroundColor: AppColors.coral.withValues(alpha: 0.55),
              disabledForegroundColor: Colors.white,
              minimumSize: const Size(140, AppLayout.minTouchHeight),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              textStyle: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            icon: const Icon(Icons.auto_awesome, size: 18),
            label: Text(
              state.requesting
                  ? '요청하는 중...'
                  : failure == null
                  ? '요약 요청하기'
                  : '다시 요청하기',
            ),
          ),
        ),
      ];
    }

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(Icons.auto_awesome, size: 18, color: AppColors.coral),
              SizedBox(width: AppSpacing.xs),
              Text(
                'AI 요약',
                style: TextStyle(
                  color: AppColors.homeInk,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ...content,
        ],
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      color: AppColors.textSecondary,
      fontSize: 14,
      height: 1.5,
    ),
  );
}

/// What the backend is doing right now, with a bar: filled while Whisper
/// reports how far it is, moving otherwise.
class _Progress extends StatelessWidget {
  const _Progress({required this.summary});

  final VideoSummary summary;

  @override
  Widget build(BuildContext context) {
    final progress = summary.progress;
    final transcribing = summary.status == VideoSummaryStatus.transcribing;
    final String label = switch (summary.status) {
      VideoSummaryStatus.queued => '다른 영상을 받아쓰는 중이라 순서를 기다리고 있어요.',
      VideoSummaryStatus.summarizing => '받아쓴 내용을 요약하는 중이에요.',
      _ =>
        progress == null || progress <= 0
            ? '영상의 말소리를 받아쓰는 중이에요.'
            : '영상의 말소리를 받아쓰는 중이에요. ${(progress * 100).round()}%',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.homeInk,
            fontSize: 14,
            fontWeight: FontWeight.w600,
            height: 1.5,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value:
                transcribing && progress != null && progress > 0
                    ? progress
                    : null,
            minHeight: 6,
            color: AppColors.coral,
            backgroundColor: AppColors.coralSoft,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        const Text(
          '영상 길이에 따라 몇 분 걸릴 수 있어요. 이 화면을 나갔다 와도 계속 진행돼요.',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 13,
            height: 1.5,
          ),
        ),
      ],
    );
  }
}

/// The summary as selectable text; the section titles the backend asks the
/// model for are set in bold.
class _SummaryText extends StatelessWidget {
  const _SummaryText(this.text);

  final String text;

  static const _headings = {'한 줄 요약', '핵심 내용', '기억할 용어', '과제·공지'};

  @override
  Widget build(BuildContext context) {
    final lines = text.split('\n');
    return SelectableText.rich(
      key: VideoSummaryCard.textKey,
      TextSpan(
        children: [
          for (var index = 0; index < lines.length; index++)
            TextSpan(
              text:
                  index == lines.length - 1
                      ? lines[index]
                      : '${lines[index]}\n',
              style:
                  _headings.contains(lines[index].trim())
                      ? const TextStyle(
                        color: AppColors.homeInk,
                        fontWeight: FontWeight.w800,
                      )
                      : null,
            ),
        ],
      ),
      style: const TextStyle(
        color: AppColors.textPrimary,
        fontSize: 15,
        height: 1.7,
      ),
    );
  }
}
