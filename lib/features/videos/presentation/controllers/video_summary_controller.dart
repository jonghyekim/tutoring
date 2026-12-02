import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tutoring/features/videos/data/video_data_providers.dart';
import 'package:tutoring/features/videos/domain/entities/video_summary.dart';
import 'package:tutoring/features/videos/domain/errors/video_exception.dart';

/// What the AI 요약 card shows for one video.
class VideoSummaryState {
  const VideoSummaryState({
    this.summary = VideoSummary.none,
    this.requesting = false,
    this.error,
  });

  /// The last answer of the server.
  final VideoSummary summary;

  /// The request to start the summary is on its way.
  final bool requesting;

  /// The server could not be asked; null when the last call went through.
  final String? error;
}

/// Follows the AI summary of one video file, by the id the backend gave it.
///
/// Opening the page only looks: a summary another student already asked for
/// shows up, nothing is started. [request] starts the work, after which the
/// server is asked every [pollInterval] until the summary is done or failed.
final videoSummaryProvider = NotifierProvider.autoDispose
    .family<VideoSummaryController, VideoSummaryState, String>(
      VideoSummaryController.new,
    );

class VideoSummaryController
    extends AutoDisposeFamilyNotifier<VideoSummaryState, String> {
  static const pollInterval = Duration(seconds: 3);

  /// Failed polls in a row before the card gives up and says so.
  static const _maxMissedPolls = 3;

  Timer? _timer;
  var _missedPolls = 0;
  var _disposed = false;

  @override
  VideoSummaryState build(String arg) {
    ref.onDispose(() {
      _disposed = true;
      _timer?.cancel();
    });
    _look();
    return const VideoSummaryState();
  }

  /// A quiet first look: with the server off the card just offers the button.
  Future<void> _look() async {
    try {
      final summary = await ref.read(videoFileRepositoryProvider).summary(arg);
      // Do not overwrite the answer to a request made in the meantime.
      if (_disposed || state.requesting || state.summary.status.isRunning) {
        return;
      }
      _show(summary);
    } catch (_) {}
  }

  Future<void> request() async {
    if (state.requesting || state.summary.status.isRunning) return;
    state = VideoSummaryState(summary: state.summary, requesting: true);
    try {
      final summary = await ref
          .read(videoFileRepositoryProvider)
          .requestSummary(arg);
      if (!_disposed) _show(summary);
    } catch (error) {
      if (_disposed) return;
      state = VideoSummaryState(
        // A failure the server reported earlier gives way to this one.
        error:
            error is VideoException
                ? error.message
                : '요약을 요청하지 못했어요. 잠시 후 다시 시도해주세요.',
      );
    }
  }

  void _show(VideoSummary summary) {
    _missedPolls = 0;
    state = VideoSummaryState(summary: summary);
    _timer?.cancel();
    if (summary.status.isRunning) _timer = Timer(pollInterval, _poll);
  }

  Future<void> _poll() async {
    try {
      final summary = await ref.read(videoFileRepositoryProvider).summary(arg);
      if (!_disposed) _show(summary);
    } catch (error) {
      if (_disposed) return;
      _missedPolls++;
      if (_missedPolls < _maxMissedPolls) {
        _timer = Timer(pollInterval, _poll);
        return;
      }
      // The server went away in the middle; stop asking and say so.
      state = VideoSummaryState(
        error:
            error is VideoException
                ? error.message
                : '요약 상태를 확인하지 못했어요. 잠시 후 다시 시도해주세요.',
      );
    }
  }
}
