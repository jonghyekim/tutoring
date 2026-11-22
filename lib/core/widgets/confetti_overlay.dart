import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:tutoring/core/theme/app_colors.dart';

/// Controller that triggers or replays a confetti burst on a [ConfettiOverlay].
class ConfettiController extends ChangeNotifier {
  int _burstCount = 0;

  /// Monotonically increasing counter incremented on each [play] call.
  int get burstCount => _burstCount;

  /// Fires a new confetti burst.
  void play() {
    _burstCount += 1;
    notifyListeners();
  }
}

/// Renders a non-interactive full-screen confetti burst when [active] is true
/// or when [controller.play] is invoked.
///
/// Inserts into the root [Overlay] when available so confetti spreads edge to
/// edge across the entire window, even when [child] sits inside a centered
/// responsive column. Falls back to a local [Stack] if no [Overlay] exists.
class ConfettiOverlay extends StatefulWidget {
  const ConfettiOverlay({
    super.key,
    required this.child,
    this.active = false,
    this.controller,
    this.duration = const Duration(milliseconds: 3000),
    this.particleCount = 110,
    this.colors = defaultColors,
    this.enableHaptics = true,
  });

  static const List<Color> defaultColors = <Color>[
    AppColors.coral,
    AppColors.coralDark,
    AppColors.yellow,
    Color(0xFFFFB703),
    AppColors.sageDark,
    Color(0xFF5FA8D3),
    Color(0xFFB388EB),
  ];

  final Widget child;
  final bool active;
  final ConfettiController? controller;
  final Duration duration;
  final int particleCount;
  final List<Color> colors;
  final bool enableHaptics;

  @override
  State<ConfettiOverlay> createState() => _ConfettiOverlayState();
}

class _ConfettiOverlayState extends State<ConfettiOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animation;
  OverlayEntry? _overlayEntry;
  List<_ConfettiParticle> _particles = const [];
  bool _renderInlineFallback = false;
  int _seed = 1;

  @override
  void initState() {
    super.initState();
    _animation = AnimationController(vsync: this, duration: widget.duration)
      ..addStatusListener(_onAnimationStatus);
    widget.controller?.addListener(_onControllerPlay);
    if (widget.active) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _triggerBurst();
      });
    }
  }

  @override
  void didUpdateWidget(covariant ConfettiOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller?.removeListener(_onControllerPlay);
      widget.controller?.addListener(_onControllerPlay);
    }
    if (oldWidget.duration != widget.duration) {
      _animation.duration = widget.duration;
    }
    if (!oldWidget.active && widget.active) {
      _scheduleBurst();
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
    if (mounted) _scheduleBurst();
  }

  void _onAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _removeOverlay();
      if (_renderInlineFallback && mounted) {
        setState(() => _renderInlineFallback = false);
      }
    }
  }

  void _scheduleBurst() {
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _triggerBurst();
      });
    } else {
      _triggerBurst();
    }
  }

  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  void _triggerBurst() {
    if (!mounted || MediaQuery.disableAnimationsOf(context)) return;
    if (widget.enableHaptics) {
      HapticFeedback.mediumImpact();
    }

    final viewportWidth = MediaQuery.sizeOf(context).width;
    final scaledCount =
        viewportWidth >= 900
            ? (widget.particleCount * 1.45).round()
            : viewportWidth >= 600
            ? (widget.particleCount * 1.2).round()
            : widget.particleCount;

    _particles = _generateParticles(
      count: scaledCount,
      colors:
          widget.colors.isEmpty ? ConfettiOverlay.defaultColors : widget.colors,
      seed: _seed++,
    );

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
                key: const ValueKey<String>('confetti_canvas'),
                painter: _ConfettiPainter(
                  particles: _particles,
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

enum _ConfettiShape { ribbon, circle, diamond, star }

class _ConfettiParticle {
  const _ConfettiParticle({
    required this.originX,
    required this.originY,
    required this.vx,
    required this.vy,
    required this.gravity,
    required this.drag,
    required this.width,
    required this.height,
    required this.rotation,
    required this.rotationSpeed,
    required this.tiltPhase,
    required this.tiltSpeed,
    required this.flutterAmplitude,
    required this.flutterFrequency,
    required this.flutterPhase,
    required this.delay,
    required this.color,
    required this.shape,
  });

  /// Normalized launch coordinates (0..1 of full viewport width/height).
  final double originX;
  final double originY;

  /// Initial velocity in normalized screen units per second.
  final double vx;
  final double vy;

  final double gravity;
  final double drag;
  final double width;
  final double height;
  final double rotation;
  final double rotationSpeed;
  final double tiltPhase;
  final double tiltSpeed;
  final double flutterAmplitude;
  final double flutterFrequency;
  final double flutterPhase;
  final double delay;
  final Color color;
  final _ConfettiShape shape;
}

List<_ConfettiParticle> _generateParticles({
  required int count,
  required List<Color> colors,
  required int seed,
}) {
  final random = math.Random(seed);
  final particles = <_ConfettiParticle>[];

  for (var i = 0; i < count; i++) {
    // 5 emitters spread across the entire viewport width:
    // left edge cannon, right edge cannon, and 3 upper bursts (left/center/right).
    final emitter = i % 5;
    final double originX;
    final double originY;
    final double angle;
    final double speed;
    final double delay;

    switch (emitter) {
      case 0:
        // Left-side cannon sweeping wide across the screen.
        originX = 0.02;
        originY = 0.64 + (random.nextDouble() - 0.5) * 0.18;
        angle = -math.pi * (0.16 + random.nextDouble() * 0.28);
        speed = 0.78 + random.nextDouble() * 0.92;
        delay = random.nextDouble() * 0.09;
      case 1:
        // Right-side cannon sweeping wide across the screen.
        originX = 0.98;
        originY = 0.64 + (random.nextDouble() - 0.5) * 0.18;
        angle = -math.pi * (0.56 + random.nextDouble() * 0.28);
        speed = 0.78 + random.nextDouble() * 0.92;
        delay = random.nextDouble() * 0.09;
      case 2:
        // Upper-left burst.
        originX = 0.24 + (random.nextDouble() - 0.5) * 0.12;
        originY = 0.18 + (random.nextDouble() - 0.5) * 0.08;
        angle = -math.pi * (0.08 + random.nextDouble() * 0.84);
        speed = 0.42 + random.nextDouble() * 0.68;
        delay = 0.05 + random.nextDouble() * 0.14;
      case 3:
        // Upper-center burst.
        originX = 0.50 + (random.nextDouble() - 0.5) * 0.14;
        originY = 0.16 + (random.nextDouble() - 0.5) * 0.08;
        angle = -math.pi * (0.08 + random.nextDouble() * 0.84);
        speed = 0.48 + random.nextDouble() * 0.72;
        delay = 0.03 + random.nextDouble() * 0.12;
      default:
        // Upper-right burst.
        originX = 0.76 + (random.nextDouble() - 0.5) * 0.12;
        originY = 0.18 + (random.nextDouble() - 0.5) * 0.08;
        angle = -math.pi * (0.08 + random.nextDouble() * 0.84);
        speed = 0.42 + random.nextDouble() * 0.68;
        delay = 0.05 + random.nextDouble() * 0.14;
    }

    final shapeIndex = random.nextInt(10);
    final _ConfettiShape shape;
    if (shapeIndex < 5) {
      shape = _ConfettiShape.ribbon;
    } else if (shapeIndex < 7) {
      shape = _ConfettiShape.circle;
    } else if (shapeIndex < 9) {
      shape = _ConfettiShape.diamond;
    } else {
      shape = _ConfettiShape.star;
    }

    final baseSize = 7.0 + random.nextDouble() * 7.0;
    particles.add(
      _ConfettiParticle(
        originX: originX,
        originY: originY,
        vx: math.cos(angle) * speed,
        vy: math.sin(angle) * speed,
        gravity: 0.68 + random.nextDouble() * 0.34,
        drag: 1.45 + random.nextDouble() * 0.80,
        width: shape == _ConfettiShape.ribbon ? baseSize * 1.4 : baseSize,
        height: shape == _ConfettiShape.ribbon ? baseSize * 0.58 : baseSize,
        rotation: random.nextDouble() * math.pi * 2,
        rotationSpeed: (random.nextDouble() - 0.5) * 9.0,
        tiltPhase: random.nextDouble() * math.pi * 2,
        tiltSpeed: 5.0 + random.nextDouble() * 7.0,
        flutterAmplitude: 0.012 + random.nextDouble() * 0.022,
        flutterFrequency: 3.0 + random.nextDouble() * 4.5,
        flutterPhase: random.nextDouble() * math.pi * 2,
        delay: delay,
        color: colors[random.nextInt(colors.length)],
        shape: shape,
      ),
    );
  }
  return particles;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter({
    required this.particles,
    required this.progress,
    required this.durationSeconds,
  });

  final List<_ConfettiParticle> particles;
  final double progress;
  final double durationSeconds;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final paint = Paint()..style = PaintingStyle.fill;
    final totalElapsed = progress * durationSeconds;
    final sizeScale = (size.shortestSide / 420).clamp(1.0, 1.35);

    for (final p in particles) {
      final t = totalElapsed - p.delay;
      if (t <= 0) continue;

      final remainingRatio = 1.0 - progress;
      final opacity =
          remainingRatio < 0.28
              ? (remainingRatio / 0.28).clamp(0.0, 1.0)
              : 1.0;
      if (opacity <= 0.01) continue;

      // Exponential drag displacement: fast launch, gentle mid-air flutter.
      final dragFactor = (1.0 - math.exp(-p.drag * t)) / p.drag;
      final flutter =
          math.sin(t * p.flutterFrequency + p.flutterPhase) *
          p.flutterAmplitude *
          math.min(1.0, t * 1.8);

      final x = (p.originX + p.vx * dragFactor + flutter) * size.width;
      final y =
          (p.originY + p.vy * dragFactor + 0.5 * p.gravity * t * t) *
          size.height;

      if (x < -32 || x > size.width + 32 || y > size.height + 32) continue;

      final tiltScale = math.cos(t * p.tiltSpeed + p.tiltPhase).abs().clamp(
        0.22,
        1.0,
      );
      final angle = p.rotation + p.rotationSpeed * t;
      final w = p.width * sizeScale;
      final h = p.height * sizeScale;

      paint.color = p.color.withValues(alpha: opacity);

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(angle);
      canvas.scale(1.0, tiltScale);

      switch (p.shape) {
        case _ConfettiShape.ribbon:
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset.zero, width: w, height: h),
              const Radius.circular(2),
            ),
            paint,
          );
        case _ConfettiShape.circle:
          canvas.drawCircle(Offset.zero, w * 0.42, paint);
        case _ConfettiShape.diamond:
          final r = w * 0.52;
          final path =
              Path()
                ..moveTo(0, -r)
                ..lineTo(r * 0.72, 0)
                ..lineTo(0, r)
                ..lineTo(-r * 0.72, 0)
                ..close();
          canvas.drawPath(path, paint);
        case _ConfettiShape.star:
          _drawSparkle(canvas, w * 0.56, paint);
      }
      canvas.restore();
    }
  }

  void _drawSparkle(Canvas canvas, double radius, Paint paint) {
    final inner = radius * 0.36;
    final path = Path();
    for (var i = 0; i < 8; i++) {
      final r = i.isEven ? radius : inner;
      final a = i * math.pi / 4;
      final dx = math.cos(a) * r;
      final dy = math.sin(a) * r;
      if (i == 0) {
        path.moveTo(dx, dy);
      } else {
        path.lineTo(dx, dy);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.particles != particles;
}
