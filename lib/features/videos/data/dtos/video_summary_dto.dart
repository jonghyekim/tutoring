import 'package:tutoring/features/videos/domain/entities/video_summary.dart';

/// The backend's `SummaryInfo` (backend/app/video_summaries.py).
class VideoSummaryDto {
  const VideoSummaryDto({
    required this.status,
    required this.progress,
    required this.summary,
    required this.message,
  });

  final String? status;
  final double? progress;
  final String? summary;
  final String? message;

  factory VideoSummaryDto.fromJson(Map<String, dynamic> json) =>
      VideoSummaryDto(
        status: json['status'] as String?,
        progress: (json['progress'] as num?)?.toDouble(),
        summary: json['summary'] as String?,
        message: json['message'] as String?,
      );

  VideoSummary toDomain() {
    final status = VideoSummaryStatus.fromApi(this.status);
    final text = summary?.trim();
    // "done" without a text is of no use to the reader.
    if (status == VideoSummaryStatus.done && (text == null || text.isEmpty)) {
      return VideoSummary.none;
    }
    return VideoSummary(
      status: status,
      progress: progress?.clamp(0.0, 1.0).toDouble(),
      text: text,
      message: message?.trim(),
    );
  }
}
