import 'package:tutoring/features/videos/domain/entities/picked_video.dart';
import 'package:tutoring/features/videos/domain/entities/video_file.dart';
import 'package:tutoring/features/videos/domain/entities/video_summary.dart';

/// The video files themselves, kept by the backend server.
///
/// Every method that talks to the server throws a `VideoException` with a
/// message for the user when it fails.
abstract interface class VideoFileRepository {
  Future<VideoFile> upload(PickedVideo video);

  /// Removes the file. A file that is already gone is not an error.
  Future<void> delete(String fileId);

  /// Address a player streams the video from.
  Uri fileUri(String fileId);

  /// Address of the JPEG poster frame.
  Uri thumbnailUri(String fileId);

  /// Where the AI summary of the video stands. Asking changes nothing.
  Future<VideoSummary> summary(String fileId);

  /// Asks the server to make the summary. It answers at once with the
  /// current state; the work itself takes minutes, so follow it with
  /// [summary]. Asking again while it runs, or after it is done, is safe.
  Future<VideoSummary> requestSummary(String fileId);
}
