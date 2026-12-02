import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tutoring/features/home/presentation/controllers/home_summary.dart';
import 'package:tutoring/features/videos/data/video_data_providers.dart';
import 'package:tutoring/features/videos/domain/entities/class_video.dart';
import 'package:tutoring/features/videos/domain/entities/picked_video.dart';
import 'package:tutoring/features/videos/domain/video_library.dart';
import 'package:tutoring/features/videos/presentation/services/video_file_picker.dart';
import 'package:tutoring/features/videos/presentation/widgets/class_video_player.dart';

export 'package:tutoring/features/videos/data/video_data_providers.dart'
    show classVideoRepositoryProvider, videoFileRepositoryProvider;

/// Videos of one class, newest first.
final classVideosProvider = StreamProvider.family<List<ClassVideo>, String>((
  ref,
  classId,
) {
  return ref.watch(classVideoRepositoryProvider).watchClassVideos(classId);
});

final videoLibraryProvider = Provider<VideoLibrary>((ref) {
  return VideoLibrary(
    files: ref.watch(videoFileRepositoryProvider),
    videos: ref.watch(classVideoRepositoryProvider),
    clock: ref.watch(homeClockProvider),
  );
});

/// Lets the tutor choose a video file; null when nothing was chosen. Tests
/// replace it, because the system file chooser cannot be driven from a test.
typedef VideoPicker = Future<PickedVideo?> Function();

final videoPickerProvider = Provider<VideoPicker>((_) => pickVideoFile);

/// Builds the player for [video], streamed from [uri]. Tests replace it,
/// because the platform video player does not exist in a widget test.
typedef VideoPlayerBuilder =
    Widget Function(ClassVideo video, Uri uri, Uri? posterUri);

final videoPlayerBuilderProvider = Provider<VideoPlayerBuilder>((_) {
  return (video, uri, posterUri) => ClassVideoPlayer(
    key: ValueKey(uri),
    uri: uri,
    aspectRatio: video.aspectRatio,
    posterUri: posterUri,
  );
});
