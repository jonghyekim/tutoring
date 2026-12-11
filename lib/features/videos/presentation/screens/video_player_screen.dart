import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tutoring/core/format/relative_time.dart';
import 'package:tutoring/core/router/app_routes.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/core/theme/app_tokens.dart';
import 'package:tutoring/core/widgets/app_page_frame.dart';
import 'package:tutoring/core/widgets/app_responsive_scaffold.dart';
import 'package:tutoring/features/home/presentation/controllers/home_summary.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_moment.dart';
import 'package:tutoring/features/mascot/presentation/widgets/mascot_corner.dart';
import 'package:tutoring/features/videos/domain/entities/class_video.dart';
import 'package:tutoring/features/videos/presentation/controllers/video_labels.dart';
import 'package:tutoring/features/videos/presentation/controllers/video_providers.dart';
import 'package:tutoring/features/videos/presentation/widgets/video_summary_card.dart';

/// One class video: the player, then its title, when it was uploaded, the
/// tutor's description and the AI summary card. Like the note reader it is
/// a focus page: a back arrow instead of the class menu.
class VideoPlayerScreen extends ConsumerWidget {
  const VideoPlayerScreen({
    super.key,
    required this.classId,
    required this.videoId,
  });

  final String classId;
  final String videoId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void back() {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go(AppRoutes.classVideos(classId));
      }
    }

    final videos = ref.watch(classVideosProvider(classId));
    ClassVideo? video;
    for (final item in videos.asData?.value ?? const <ClassVideo>[]) {
      if (item.id == videoId) video = item;
    }

    final Widget body;
    if (video != null) {
      body = _VideoPage(video: video);
    } else if (videos.isLoading) {
      body = const Center(
        child: CircularProgressIndicator(color: AppColors.coral),
      );
    } else {
      // Deleted meanwhile, or the list could not be read.
      body = AppPageBody(
        children: [
          const SizedBox(height: 40),
          const Icon(
            Icons.videocam_off_outlined,
            color: AppColors.textFaint,
            size: 40,
          ),
          const SizedBox(height: 16),
          const Text(
            '영상을 찾을 수 없어요.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.homeInk,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            '삭제됐거나 지금은 불러올 수 없는 영상이에요.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          Center(
            child: TextButton(
              onPressed: back,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.homeBrown,
                minimumSize: const Size(64, AppLayout.minTouchHeight),
              ),
              child: const Text(
                '영상 목록으로',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      );
    }

    return AppResponsiveScaffold(
      leading: IconButton(
        tooltip: '영상 목록으로',
        onPressed: back,
        icon: const Icon(Icons.arrow_back),
      ),
      title: const Text('영상'),
      // The mascot comes out for a word once the video is there.
      corner:
          video == null
              ? null
              : const MascotCorner.peek(moment: MascotMoment.videoOpened),
      body: body,
    );
  }
}

class _VideoPage extends ConsumerWidget {
  const _VideoPage({required this.video});

  final ClassVideo video;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final files = ref.watch(videoFileRepositoryProvider);
    final buildPlayer = ref.watch(videoPlayerBuilderProvider);
    final now = ref.watch(homeClockProvider)();
    final duration = videoDurationLabel(video.durationSeconds);
    return AppPageBody(
      top: AppSpacing.lg,
      children: [
        buildPlayer(
          video,
          files.fileUri(video.fileId),
          video.hasThumbnail ? files.thumbnailUri(video.fileId) : null,
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          video.title,
          style: const TextStyle(
            color: AppColors.homeInk,
            fontSize: 22,
            fontWeight: FontWeight.w800,
            letterSpacing: -.4,
            height: 1.3,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          [
            relativeTimeLabel(video.createdAt, now: now),
            if (duration != null) duration,
          ].join(' · '),
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
        if (video.description.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: AppColors.border),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              video.description,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 15,
                height: 1.6,
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        VideoSummaryCard(video: video),
      ],
    );
  }
}
