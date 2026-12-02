/// What the backend found in an uploaded video file.
class VideoFile {
  const VideoFile({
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
}
