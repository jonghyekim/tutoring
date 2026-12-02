import 'package:file_selector/file_selector.dart';
import 'package:tutoring/features/videos/domain/entities/picked_video.dart';

/// Opens the system file chooser limited to video files. Null when the
/// tutor closes it without choosing.
Future<PickedVideo?> pickVideoFile() async {
  const videos = XTypeGroup(
    label: '영상',
    extensions: PickedVideo.allowedExtensions,
    mimeTypes: ['video/mp4', 'video/quicktime', 'video/x-m4v', 'video/webm'],
    uniformTypeIdentifiers: ['public.movie'],
    webWildCards: ['video/*'],
  );
  final file = await openFile(acceptedTypeGroups: const [videos]);
  if (file == null) return null;
  return PickedVideo(
    name: file.name,
    sizeBytes: await file.length(),
    openRead: file.openRead,
  );
}
