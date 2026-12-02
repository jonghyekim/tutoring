import 'package:tutoring/features/videos/domain/entities/class_video.dart';

/// The list of videos a class sees (Firestore).
abstract interface class ClassVideoRepository {
  /// Videos of one class, newest first.
  Stream<List<ClassVideo>> watchClassVideos(String classId);

  /// Creates [video] when its id is empty, otherwise overwrites the stored
  /// one. Returns the id.
  Future<String> saveVideo(ClassVideo video);

  Future<void> deleteVideo({required String classId, required String videoId});
}
