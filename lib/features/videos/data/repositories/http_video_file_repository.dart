import 'package:tutoring/features/videos/data/data_sources/video_file_remote_data_source.dart';
import 'package:tutoring/features/videos/domain/entities/picked_video.dart';
import 'package:tutoring/features/videos/domain/entities/video_file.dart';
import 'package:tutoring/features/videos/domain/entities/video_summary.dart';
import 'package:tutoring/features/videos/domain/repositories/video_file_repository.dart';

class HttpVideoFileRepository implements VideoFileRepository {
  const HttpVideoFileRepository(this._remoteDataSource);

  final VideoFileRemoteDataSource _remoteDataSource;

  @override
  Future<VideoFile> upload(PickedVideo video) async {
    final dto = await _remoteDataSource.upload(
      fileName: video.name,
      sizeBytes: video.sizeBytes,
      bytes: video.openRead(),
    );
    return dto.toDomain();
  }

  @override
  Future<void> delete(String fileId) => _remoteDataSource.delete(fileId);

  @override
  Uri fileUri(String fileId) => _remoteDataSource.fileUri(fileId);

  @override
  Uri thumbnailUri(String fileId) => _remoteDataSource.thumbnailUri(fileId);

  @override
  Future<VideoSummary> summary(String fileId) async =>
      (await _remoteDataSource.summary(fileId)).toDomain();

  @override
  Future<VideoSummary> requestSummary(String fileId) async =>
      (await _remoteDataSource.requestSummary(fileId)).toDomain();
}
