import 'package:tutoring/features/videos/domain/entities/class_video.dart';
import 'package:tutoring/features/videos/domain/entities/picked_video.dart';
import 'package:tutoring/features/videos/domain/errors/video_exception.dart';
import 'package:tutoring/features/videos/domain/repositories/class_video_repository.dart';
import 'package:tutoring/features/videos/domain/repositories/video_file_repository.dart';

/// Adds and removes class videos. A video is two things, the file on the
/// backend and the document the class lists, and this keeps them in step.
class VideoLibrary {
  const VideoLibrary({
    required VideoFileRepository files,
    required ClassVideoRepository videos,
    required DateTime Function() clock,
  }) : _files = files,
       _videos = videos,
       _clock = clock;

  final VideoFileRepository _files;
  final ClassVideoRepository _videos;
  final DateTime Function() _clock;

  /// Uploads [file] and lists it in the class. Throws a [VideoException]
  /// with a message for the tutor; nothing is left behind when it fails.
  Future<ClassVideo> add({
    required String classId,
    required String userId,
    required String title,
    required String description,
    required PickedVideo file,
  }) async {
    final stored = await _files.upload(file);
    final now = _clock();
    final video = ClassVideo(
      id: '',
      classId: classId,
      title: title.trim(),
      description: description.trim(),
      fileId: stored.id,
      fileName: stored.fileName,
      sizeBytes: stored.sizeBytes,
      durationSeconds: stored.durationSeconds,
      width: stored.width,
      height: stored.height,
      hasAudio: stored.hasAudio,
      hasThumbnail: stored.hasThumbnail,
      createdBy: userId,
      createdAt: now,
      updatedAt: now,
    );
    try {
      final id = await _videos.saveVideo(video);
      return video.copyWith(id: id);
    } catch (_) {
      // The class never saw this file, so do not keep it on the server.
      try {
        await _files.delete(stored.id);
      } catch (_) {}
      throw const VideoException('영상 정보를 저장하지 못했어요. 잠시 후 다시 시도해주세요.');
    }
  }

  /// Takes [video] off the class list, then removes its file. The file is
  /// removed on a best-effort basis: once the document is gone nobody can
  /// reach the video, even if the server is off right now.
  Future<void> remove(ClassVideo video) async {
    await _videos.deleteVideo(classId: video.classId, videoId: video.id);
    try {
      await _files.delete(video.fileId);
    } catch (_) {}
  }
}
