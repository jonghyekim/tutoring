import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

/// Controller that triggers or replays a rain shower on a [RainDropOverlay].
class RainDropController extends ChangeNotifier {
  int _burstCount = 0;

  /// Monotonically increasing counter incremented on each [play] call.
  int get burstCount => _burstCount;

  /// Plays a new gentle rain animation.
  void play() {
    _burstCount += 1;
    notifyListeners();
  }
}

/// Renders a non-interactive full-screen soft rain & cloud animation when
/// [active] is true or when [controller.play] is invoked.
///
/// Uses the root [Overlay] when available so raindrops span edge to edge
/// across desktop/tablet/mobile viewports without blocking taps.
class RainDropOverlay extends StatefulWidget {
  const RainDropOverlay({
    super.key,
    required this.child,
    this.active = false,
    this.controller,
    this.duration = const Duration(milliseconds: 2800),
    this.dropCount = 64,
    this.enableHaptics = true,
  });

  final Widget child;
  final bool active;
  final RainDropController? controller;
  final Duration duration;
  final int dropCount;
  final bool enableHaptics;

  @override
  State<RainDropOverlay> createState() => _RainDropOverlayState();
}

class _RainDropOverlayState extends State<RainDropOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animation;
  OverlayEntry? _overlayEntry;
  List<_RainDrop> _drops = const [];
  bool _renderInlineFallback = false;
  int _seed = 101;

  @override
  void initState() {
    super.initState();
    _animation = AnimationController(vsync: this, duration: widget.duration)
      ..addStatusListener(_onAnimationStatus);
    widget.controller?.addListener(_onControllerPlay);
    if (widget.active) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _triggerRain();
      });
    }
  }

  @override
  void didUpdateWidget(covariant RainDropOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.removeListener(_onControllerPlay);
      widget.controller?.addListener(_onControllerPlay);
    }
    if (oldWidget.duration != widget.duration) {
      _animation.duration = widget.duration;
    }
    if (!oldWidget.active && widget.active) {
      _scheduleRain();
    }
  }

  @override
  void dispose() {
    _removeOverlay();
    widget.controller?.removeListener(_onControllerPlay);
    _animation.removeStatusListener(_onAnimationStatus);
    _animation.dispose();
    super.dispose();
  }

  void _onControllerPlay() {
    if (mounted) _scheduleRain();
  }

  void _onAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _removeOverlay();
      if (_renderInlineFallback && mounted) {
        setState(() => _renderInlineFallback = false);
      }
    }
  }

  void _scheduleRain() {
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _triggerRain();
      });
    } else {
      _triggerRain();
    }
  }

  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  void _triggerRain() {
    if (!mounted || MediaQuery.disableAnimationsOf(context)) return;
    if (widget.enableHaptics) {
      HapticFeedback.lightImpact();
    }

    final viewportWidth = MediaQuery.sizeOf(context).width;
    final scaledCount =
        viewportWidth >= 900
            ? (widget.dropCount * 1.45).round()
            : viewportWidth >= 600
            ? (widget.dropCount * 1.2).round()
            : widget.dropCount;

    _drops = _generateDrops(count: scaledCount, seed: _seed++);

    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay != null) {
      if (_overlayEntry == null) {
        _overlayEntry = OverlayEntry(builder: _buildOverlayLayer);
        overlay.insert(_overlayEntry!);
      } else {
        _overlayEntry!.markNeedsBuild();
      }
      if (_renderInlineFallback) {
        setState(() => _renderInlineFallback = false);
      }
    } else {
      setState(() => _renderInlineFallback = true);
    }

    _animation.forward(from: 0);
  }

  Widget _buildOverlayLayer(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _animation,
            builder: (context, _) {
              if (_animation.isCompleted || _animation.isDismissed) {
                return const SizedBox.shrink();
              }
              return CustomPaint(
                key: const ValueKey<String>('rain_canvas'),
                painter: _RainPainter(
                  drops: _drops,
                  progress: _animation.value,
                  durationSeconds: widget.duration.inMilliseconds / 1000,
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_renderInlineFallback) {
      return widget.child;
    }
    return Stack(
      fit: StackFit.passthrough,
      children: [widget.child, _buildOverlayLayer(context)],
    );
  }
}

class _RainDrop {
  const _RainDrop({
    required this.startX,
    required this.startY,
    required this.speedY,
    required this.windX,
    required this.length,
    required this.thickness,
    required this.opacity,
    required this.splashY,
    required this.color,
  });

  final double startX;
  final double startY;
  final double speedY;
  final double windX;
  final double length;
  final double thickness;
  final double opacity;
  final double splashY;
  final Color color;
}

const List<Color> _rainPalette = <Color>[
  Color(0xFF7FA6CF),
  Color(0xFF9AB9DB),
  Color(0xFF6B8FB8),
  Color(0xFFB3CAE3),
];

List<_RainDrop> _generateDrops({required int count, required int seed}) {
  final random = math.Random(seed);
  final drops = <_RainDrop>[];

  for (var i = 0; i < count; i++) {
    // Depth factor (0 = far/soft, 1 = close/crisp) for subtle parallax.
    final depth = random.nextDouble();
    drops.add(
      _RainDrop(
        startX: random.nextDouble() * 1.12 - 0.04,
        startY: -0.05 - random.nextDouble() * 0.95,
        speedY: 0.58 + depth * 0.48,
        windX: -0.05 - depth * 0.03,
        length: 14.0 + depth * 18.0,
        thickness: 1.6 + depth * 1.4,
        opacity: 0.35 + depth * 0.42,
        splashY: 0.84 + random.nextDouble() * 0.13,
        color: _rainPalette[random.nextInt(_rainPalette.length)],
      ),
    );
  }
  return drops;
}

class _RainPainter extends CustomPainter {
  _RainPainter({
    required this.drops,
    required this.progress,
    required this.durationSeconds,
  });

  final List<_RainDrop> drops;
  final double progress;
  final double durationSeconds;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final elapsed = progress * durationSeconds;

    // Smooth global fade-in & fade-out envelope.
    final double envelope;
    if (progress < 0.14) {
      envelope = (progress / 0.14).clamp(0.0, 1.0);
    } else if (progress > 0.72) {
      envelope = ((1.0 - progress) / 0.28).clamp(0.0, 1.0);
    } else {
      envelope = 1.0;
    }
    if (envelope <= 0.01) return;

    _paintTopClouds(canvas, size, envelope, progress);

    final dropPaint =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round;

    final ripplePaint =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4;

    final sizeScale = (size.shortestSide / 420).clamp(1.0, 1.3);

    for (final d in drops) {
      final rawY = d.startY + d.speedY * elapsed;
      final xNorm = d.startX + d.windX * elapsed;
      final x = xNorm * size.width;
      final y = rawY * size.height;

      // Draw falling streak while above its splash plane.
      if (rawY >= -0.08 && rawY <= d.splashY) {
        final len = d.length * sizeScale;
        final dx = d.windX * len * 0.45;
        dropPaint
          ..color = d.color.withValues(alpha: d.opacity * envelope)
          ..strokeWidth = d.thickness * sizeScale;
        canvas.drawLine(Offset(x, y), Offset(x + dx, y + len), dropPaint);
      } else if (rawY > d.splashY) {
        // Brief gentle ripple ring after the drop hits near the bottom.
        final sinceHit = rawY - d.splashY;
        const rippleSpan = 0.16;
        if (sinceHit < rippleSpan) {
          final t = sinceHit / rippleSpan;
          final hitX =
              (d.startX + d.windX * ((d.splashY - d.startY) / d.speedY)) *
              size.width;
          final hitY = d.splashY * size.height;
          final radius = (4.0 + t * 14.0) * sizeScale;
          ripplePaint.color = d.color.withValues(
            alpha: (1.0 - t) * d.opacity * 0.75 * envelope,
          );
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset(hitX, hitY),
              width: radius * 2.0,
              height: radius * 0.65,
            ),
            ripplePaint,
          );
        }
      }
    }
  }

  void _paintTopClouds(
    Canvas canvas,
    Size size,
    double envelope,
    double progress,
  ) {
    final cloudPaint =
        Paint()
          ..style = PaintingStyle.fill
          ..color = const Color(0xFFB7CBE0).withValues(alpha: 0.22 * envelope);

    final drift = (progress - 0.5) * 32.0;
    final cloudCenters = <Offset>[
      Offset(size.width * 0.18 + drift, 26),
      Offset(size.width * 0.50 - drift * 0.7, 20),
      Offset(size.width * 0.82 + drift * 0.9, 28),
    ];

    final scale = (size.width / 460).clamp(0.95, 1.8);
    for (final center in cloudCenters) {
      canvas.drawCircle(center, 26 * scale, cloudPaint);
      canvas.drawCircle(
        center.translate(-22 * scale, 6 * scale),
        18 * scale,
        cloudPaint,
      );
      canvas.drawCircle(
        center.translate(22 * scale, 6 * scale),
        20 * scale,
        cloudPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RainPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.drops != drops;
}
