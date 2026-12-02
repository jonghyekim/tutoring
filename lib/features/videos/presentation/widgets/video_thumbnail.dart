import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/features/videos/domain/entities/class_video.dart';
import 'package:tutoring/features/videos/presentation/controllers/video_labels.dart';
import 'package:tutoring/features/videos/presentation/controllers/video_providers.dart';

/// 16:9 poster of a video with its length in the corner. Shows a dark tile
/// with a play icon when there is no poster or the server does not answer.
class VideoThumbnail extends ConsumerWidget {
  const VideoThumbnail({super.key, required this.video, this.radius = 10});

  final ClassVideo video;
  final double radius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final duration = videoDurationLabel(video.durationSeconds);
    const placeholder = _Placeholder();
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: AppColors.noteCode),
            if (video.hasThumbnail)
              Image.network(
                ref
                    .watch(videoFileRepositoryProvider)
                    .thumbnailUri(video.fileId)
                    .toString(),
                // A portrait recording keeps its shape between dark bars.
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => placeholder,
              )
            else
              placeholder,
            if (duration != null)
              Positioned(
                right: 6,
                bottom: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    duration,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder();

  @override
  Widget build(BuildContext context) => const Center(
    child: Icon(Icons.play_circle_outline, color: Colors.white70, size: 30),
  );
}
