import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/core/theme/app_tokens.dart';
import 'package:tutoring/features/mascot/presentation/controllers/mascot_providers.dart';
import 'package:tutoring/features/videos/presentation/controllers/video_labels.dart';
import 'package:video_player/video_player.dart';

/// Streams the video at [uri] and gives it lecture controls: play and pause
/// (also by tapping the picture), ten seconds back and forward, a bar to
/// seek on, and the playback speed.
///
/// The picture never grows taller than 60% of the window, so a portrait
/// recording leaves room for the page under it.
class ClassVideoPlayer extends ConsumerStatefulWidget {
  const ClassVideoPlayer({
    super.key,
    required this.uri,
    required this.aspectRatio,
    this.posterUri,
  });

  final Uri uri;

  /// Shape of the frame before the video has loaded.
  final double aspectRatio;

  /// Still image shown while the video loads.
  final Uri? posterUri;

  static const playButtonKey = Key('class-video-play');
  static const speeds = [0.75, 1.0, 1.25, 1.5, 2.0];

  @override
  ConsumerState<ClassVideoPlayer> createState() => _ClassVideoPlayerState();
}

class _ClassVideoPlayerState extends ConsumerState<ClassVideoPlayer> {
  late VideoPlayerController _controller;
  var _ready = false;
  var _failed = false;

  @override
  void initState() {
    super.initState();
    _open();
  }

  void _open() {
    final controller = VideoPlayerController.networkUrl(widget.uri);
    _controller = controller;
    // Watching counts as using the app, even with no touch or key for a
    // long time; the mascot measures how long the learner has been at it.
    final mascotTalk = ref.read(mascotTalkProvider.notifier);
    controller.addListener(() {
      if (controller.value.isPlaying) mascotTalk.recordActivity();
    });
    controller.initialize().then(
      (_) {
        if (mounted && controller == _controller) setState(() => _ready = true);
      },
      onError: (Object _) {
        if (mounted && controller == _controller) {
          setState(() => _failed = true);
        }
      },
    );
  }

  void _retry() {
    final old = _controller;
    setState(() {
      _ready = false;
      _failed = false;
      _open();
    });
    old.dispose();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _togglePlay() async {
    final value = _controller.value;
    if (value.isPlaying) {
      await _controller.pause();
      return;
    }
    if (value.isCompleted) await _controller.seekTo(Duration.zero);
    await _controller.play();
  }

  Future<void> _skip(int seconds) async {
    final value = _controller.value;
    final target = value.position + Duration(seconds: seconds);
    await _controller.seekTo(
      target < Duration.zero
          ? Duration.zero
          : target > value.duration
          ? value.duration
          : target,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return _Frame(
        aspectRatio: widget.aspectRatio,
        child: _Failure(onRetry: _retry),
      );
    }
    if (!_ready) {
      return _Frame(
        aspectRatio: widget.aspectRatio,
        child: _Loading(posterUri: widget.posterUri),
      );
    }
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: _controller,
      builder: (context, value, _) {
        if (value.hasError) {
          return _Frame(
            aspectRatio: widget.aspectRatio,
            child: _Failure(onRetry: _retry),
          );
        }
        final aspectRatio =
            value.aspectRatio > 0 ? value.aspectRatio : widget.aspectRatio;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            _Frame(
              aspectRatio: aspectRatio,
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _togglePlay,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      VideoPlayer(_controller),
                      if (!value.isPlaying)
                        Center(
                          child: Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.55),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              value.isCompleted
                                  ? Icons.replay
                                  : Icons.play_arrow,
                              color: Colors.white,
                              size: 36,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            VideoProgressIndicator(
              _controller,
              allowScrubbing: true,
              padding: const EdgeInsets.symmetric(vertical: 10),
              colors: const VideoProgressColors(
                playedColor: AppColors.coral,
                bufferedColor: AppColors.border,
                backgroundColor: AppColors.softGray,
              ),
            ),
            Row(
              children: [
                IconButton(
                  key: ClassVideoPlayer.playButtonKey,
                  tooltip:
                      value.isPlaying
                          ? '일시정지'
                          : value.isCompleted
                          ? '처음부터 다시 보기'
                          : '재생',
                  onPressed: _togglePlay,
                  color: AppColors.homeInk,
                  icon: Icon(
                    value.isPlaying
                        ? Icons.pause
                        : value.isCompleted
                        ? Icons.replay
                        : Icons.play_arrow,
                  ),
                ),
                IconButton(
                  tooltip: '10초 뒤로',
                  onPressed: () => _skip(-10),
                  color: AppColors.textSecondary,
                  icon: const Icon(Icons.replay_10),
                ),
                IconButton(
                  tooltip: '10초 앞으로',
                  onPressed: () => _skip(10),
                  color: AppColors.textSecondary,
                  icon: const Icon(Icons.forward_10),
                ),
                const SizedBox(width: AppSpacing.xxs),
                Expanded(
                  child: Text(
                    '${videoTimeLabel(value.position)} / '
                    '${videoTimeLabel(value.duration)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                PopupMenuButton<double>(
                  tooltip: '재생 속도',
                  initialValue: value.playbackSpeed,
                  onSelected: _controller.setPlaybackSpeed,
                  itemBuilder:
                      (_) => [
                        for (final speed in ClassVideoPlayer.speeds)
                          PopupMenuItem(
                            value: speed,
                            child: Text(_speedLabel(speed)),
                          ),
                      ],
                  child: Container(
                    constraints: const BoxConstraints(
                      minWidth: 56,
                      minHeight: AppLayout.minTouchHeight,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      _speedLabel(value.playbackSpeed),
                      style: const TextStyle(
                        color: AppColors.homeInk,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// "1x", "1.25x".
String _speedLabel(double speed) {
  final text = speed.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  return '${text}x';
}

/// Black rounded box in the shape of the video, centred, at most 60% of the
/// window tall.
class _Frame extends StatelessWidget {
  const _Frame({required this.aspectRatio, required this.child});

  final double aspectRatio;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.6;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.min(constraints.maxWidth, maxHeight * aspectRatio);
        return Center(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              width: width,
              height: width / aspectRatio,
              child: ColoredBox(color: Colors.black, child: child),
            ),
          ),
        );
      },
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading({required this.posterUri});

  final Uri? posterUri;

  @override
  Widget build(BuildContext context) {
    final poster = posterUri;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (poster != null)
          Image.network(
            poster.toString(),
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        const Center(child: CircularProgressIndicator(color: Colors.white)),
      ],
    );
  }
}

class _Failure extends StatelessWidget {
  const _Failure({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.videocam_off_outlined, color: Colors.white70),
          const SizedBox(height: AppSpacing.xs),
          const Text(
            '영상을 재생할 수 없어요.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          const Text(
            '영상 서버(백엔드)가 켜져 있는지 확인해주세요.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70, fontSize: 13),
          ),
          TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              minimumSize: const Size(64, AppLayout.minTouchHeight),
            ),
            child: const Text('다시 시도'),
          ),
        ],
      ),
    ),
  );
}
