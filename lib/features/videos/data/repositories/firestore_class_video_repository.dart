import 'package:tutoring/features/videos/data/data_sources/class_video_remote_data_source.dart';
import 'package:tutoring/features/videos/data/dtos/class_video_dto.dart';
import 'package:tutoring/features/videos/domain/entities/class_video.dart';
import 'package:tutoring/features/videos/domain/repositories/class_video_repository.dart';

class FirestoreClassVideoRepository implements ClassVideoRepository {
  const FirestoreClassVideoRepository(this._remoteDataSource);

  final ClassVideoRemoteDataSource _remoteDataSource;

  @override
  Stream<List<ClassVideo>> watchClassVideos(String classId) => _remoteDataSource
      .watchClassVideos(classId)
      .map(
        (rows) => [
          for (final row in rows)
            if (row.toDomain() case final video?) video,
        ],
      );

  @override
  Future<String> saveVideo(ClassVideo video) =>
      _remoteDataSource.save(ClassVideoDto.fromDomain(video));

  @override
  Future<void> deleteVideo({
    required String classId,
    required String videoId,
  }) => _remoteDataSource.delete(classId, videoId);
}
