/// Where the AI summary of a video stands on the backend
/// (`SummaryStatus` in backend/app/video_summaries.py).
enum VideoSummaryStatus {
  /// Nobody has asked for it yet.
  none('none'),

  /// Waiting for another video to be transcribed first.
  queued('queued'),

  /// Whisper is writing down what is said in the video.
  transcribing('transcribing'),

  /// The transcript is being summarised.
  summarizing('summarizing'),
  done('done'),
  failed('failed');

  const VideoSummaryStatus(this.apiValue);

  final String apiValue;

  static VideoSummaryStatus fromApi(String? value) => switch (value) {
    'queued' => VideoSummaryStatus.queued,
    'transcribing' => VideoSummaryStatus.transcribing,
    'summarizing' => VideoSummaryStatus.summarizing,
    'done' => VideoSummaryStatus.done,
    'failed' => VideoSummaryStatus.failed,
    _ => VideoSummaryStatus.none,
  };

  /// The backend is still working on it.
  bool get isRunning =>
      this == VideoSummaryStatus.queued ||
      this == VideoSummaryStatus.transcribing ||
      this == VideoSummaryStatus.summarizing;
}

class VideoSummary {
  const VideoSummary({
    required this.status,
    this.progress,
    this.text,
    this.message,
  });

  static const none = VideoSummary(status: VideoSummaryStatus.none);

  final VideoSummaryStatus status;

  /// Share of the video transcribed so far, 0 to 1; only while
  /// [VideoSummaryStatus.transcribing].
  final double? progress;

  /// The summary, once [VideoSummaryStatus.done].
  final String? text;

  /// Why it failed, written for the student.
  final String? message;
}
