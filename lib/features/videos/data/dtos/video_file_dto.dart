import 'package:tutoring/features/videos/domain/entities/video_file.dart';

/// The backend's answer to an upload (`VideoInfo` in backend/app/videos.py).
class VideoFileDto {
  const VideoFileDto({
    required this.id,
    required this.fileName,
    required this.sizeBytes,
    required this.durationSeconds,
    required this.width,
    required this.height,
    required this.hasAudio,
    required this.hasThumbnail,
  });

  final String id;
  final String fileName;
  final int sizeBytes;
  final double? durationSeconds;
  final int width;
  final int height;
  final bool hasAudio;
  final bool hasThumbnail;

  /// Throws a [FormatException] when the answer has no usable id.
  factory VideoFileDto.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('video id missing');
    }
    return VideoFileDto(
      id: id,
      fileName: json['fileName'] as String? ?? '',
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
      durationSeconds: (json['durationSeconds'] as num?)?.toDouble(),
      width: (json['width'] as num?)?.toInt() ?? 0,
      height: (json['height'] as num?)?.toInt() ?? 0,
      hasAudio: json['hasAudio'] as bool? ?? true,
      hasThumbnail: json['hasThumbnail'] as bool? ?? false,
    );
  }

  VideoFile toDomain() => VideoFile(
    id: id,
    fileName: fileName,
    sizeBytes: sizeBytes,
    durationSeconds: durationSeconds,
    width: width,
    height: height,
    hasAudio: hasAudio,
    hasThumbnail: hasThumbnail,
  );
}
