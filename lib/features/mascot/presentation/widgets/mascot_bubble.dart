import 'package:flutter/material.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_speech.dart';

/// The mascot's speech bubble: a white card with a tail on its left that
/// points at the mascot standing beside it.
///
/// It is as wide as its text needs, up to the width it is given. From top to
/// bottom it shows the [MascotSpeech.title] (an exercise's name), the
/// message, the small-print note, how far the mascot has got with the
/// exercise ([progress]), then the buttons and "그만 보기" on one wrapping
/// row. The close button sits in the top right corner.
///
/// A remark ([MascotSpeech.isRemark]) is only its line in a smaller card: no
/// button and no close button. A tap anywhere on it calls [onClose].
class MascotBubble extends StatelessWidget {
  const MascotBubble({
    super.key,
    required this.speech,
    required this.onReply,
    required this.onClose,
    this.onStop,
    this.progress,
    this.progressHint,
    this.tailFromBottom = 56,
  });

  final MascotSpeech speech;
  final ValueChanged<MascotReply> onReply;
  final VoidCallback onClose;

  /// "그만 보기". Shown only when the speech offers it.
  final VoidCallback? onStop;

  /// How far the mascot has got with the exercise it shows, such as
  /// "3 / 10"; null when it shows none. [progressHint] stands beside it in
  /// small print and says how much there is to do, such as "양쪽 5초씩".
  final String? progress;
  final String? progressHint;

  /// How far above the bubble's bottom edge the tail points. Kept inside
  /// the bubble's straight left edge when the bubble is short.
  final double tailFromBottom;

  static const closeKey = Key('mascot-bubble-close');
  static const progressKey = Key('mascot-bubble-progress');
  static const remarkKey = Key('mascot-bubble-remark');
  static const stopKey = Key('mascot-bubble-stop');
  static Key replyKey(MascotReply reply) =>
      Key('mascot-bubble-reply-${reply.name}');

  /// Widest the bubble gets, tail included.
  static const maxWidth = 320.0;

  static const _tailWidth = 9.0;
  static const _radius = 16.0;
  static const _closeRoom = 26.0;

  static const _messageStyle = TextStyle(
    color: AppColors.homeInk,
    fontSize: 14.5,
    height: 1.45,
    fontWeight: FontWeight.w500,
  );

  @override
  Widget build(BuildContext context) {
    if (speech.isRemark) {
      return _RemarkBubble(
        message: speech.message,
        onTap: onClose,
        tailFromBottom: tailFromBottom,
      );
    }
    final title = speech.title;
    final note = speech.note;
    final progress = this.progress;
    final progressHint = this.progressHint;
    final showStop = speech.offersStop && onStop != null;
    final hasButtons = speech.actions.isNotEmpty || showStop;

    return Semantics(
      container: true,
      liveRegion: true,
      child: CustomPaint(
        painter: _BubblePainter(
          tailWidth: _tailWidth,
          radius: _radius,
          tailFromBottom: tailFromBottom,
        ),
        child: Padding(
          padding: const EdgeInsets.only(left: _tailWidth),
          child: Stack(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(14, 12, 14, hasButtons ? 6 : 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Room for the close button beside the first line: the
                    // title when there is one, so that the message below it
                    // has the whole width; else the message.
                    if (title != null) ...[
                      Padding(
                        padding: const EdgeInsets.only(right: _closeRoom),
                        child: Text(
                          title,
                          style: const TextStyle(
                            color: AppColors.homeBrown,
                            fontSize: 15,
                            height: 1.4,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(speech.message, style: _messageStyle),
                    ] else
                      Padding(
                        padding: const EdgeInsets.only(right: _closeRoom),
                        child: Text(speech.message, style: _messageStyle),
                      ),
                    if (note != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        note,
                        style: const TextStyle(
                          color: AppColors.homeMuted,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                    if (progress != null) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.homeSage,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              progress,
                              key: progressKey,
                              style: const TextStyle(
                                color: AppColors.homeInk,
                                fontSize: 14,
                                height: 1.4,
                                fontWeight: FontWeight.w700,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                          if (progressHint != null)
                            Text(
                              progressHint,
                              style: const TextStyle(
                                color: AppColors.homeMuted,
                                fontSize: 12.5,
                                height: 1.4,
                              ),
                            ),
                        ],
                      ),
                    ],
                    if (hasButtons) ...[
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          for (final action in speech.actions)
                            _ReplyButton(
                              key: replyKey(action.reply),
                              action: action,
                              onPressed: () => onReply(action.reply),
                            ),
                          if (showStop)
                            TextButton(
                              key: stopKey,
                              onPressed: onStop,
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.homeMuted,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
                                minimumSize: const Size(0, 36),
                                tapTargetSize: MaterialTapTargetSize.padded,
                                textStyle: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              child: const Text('그만 보기'),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              Positioned(
                top: 0,
                right: 0,
                child: IconButton(
                  key: closeKey,
                  tooltip: '닫기',
                  onPressed: onClose,
                  constraints: const BoxConstraints.tightFor(
                    width: 48,
                    height: 48,
                  ),
                  padding: EdgeInsets.zero,
                  iconSize: 16,
                  color: AppColors.textFaint,
                  icon: const Icon(Icons.close),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One line in a small card that closes when it is tapped.
class _RemarkBubble extends StatelessWidget {
  const _RemarkBubble({
    required this.message,
    required this.onTap,
    required this.tailFromBottom,
  });

  final String message;
  final VoidCallback onTap;
  final double tailFromBottom;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    button: true,
    child: MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        key: MascotBubble.remarkKey,
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: CustomPaint(
          painter: _BubblePainter(
            tailWidth: MascotBubble._tailWidth,
            radius: MascotBubble._radius,
            tailFromBottom: tailFromBottom,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              MascotBubble._tailWidth + 14,
              10,
              14,
              10,
            ),
            child: Text(message, style: MascotBubble._messageStyle),
          ),
        ),
      ),
    ),
  );
}

class _ReplyButton extends StatelessWidget {
  const _ReplyButton({
    super.key,
    required this.action,
    required this.onPressed,
  });

  final MascotSpeechAction action;
  final VoidCallback onPressed;

  static const _shape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(12)),
  );
  static const _padding = EdgeInsets.symmetric(horizontal: 16);
  static const _textStyle = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w600,
  );

  @override
  Widget build(BuildContext context) {
    // 40 tall to the eye, 48 to the finger.
    if (action.primary) {
      return FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.coral,
          foregroundColor: Colors.white,
          padding: _padding,
          minimumSize: const Size(0, 40),
          tapTargetSize: MaterialTapTargetSize.padded,
          shape: _shape,
          textStyle: _textStyle,
        ),
        child: Text(action.label),
      );
    }
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.homeInk,
        side: const BorderSide(color: AppColors.border),
        padding: _padding,
        minimumSize: const Size(0, 40),
        tapTargetSize: MaterialTapTargetSize.padded,
        shape: _shape,
        textStyle: _textStyle,
      ),
      child: Text(action.label),
    );
  }
}

/// White rounded card with a triangular tail on the left edge, a hairline
/// border and a soft shadow.
class _BubblePainter extends CustomPainter {
  const _BubblePainter({
    required this.tailWidth,
    required this.radius,
    required this.tailFromBottom,
  });

  final double tailWidth;
  final double radius;
  final double tailFromBottom;

  static const _tailHalfHeight = 7.0;

  @override
  void paint(Canvas canvas, Size size) {
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(tailWidth, 0, size.width - tailWidth, size.height),
      Radius.circular(radius),
    );
    // Keep the tail on the straight part of the left edge.
    final lowest = size.height - radius - _tailHalfHeight;
    final highest = radius + _tailHalfHeight;
    final tailY =
        lowest <= highest
            ? size.height / 2
            : (size.height - tailFromBottom).clamp(highest, lowest);
    final tail =
        Path()
          ..moveTo(tailWidth + 1, tailY - _tailHalfHeight)
          ..lineTo(0, tailY)
          ..lineTo(tailWidth + 1, tailY + _tailHalfHeight)
          ..close();
    final outline = Path.combine(
      PathOperation.union,
      Path()..addRRect(body),
      tail,
    );

    canvas.drawPath(
      outline.shift(const Offset(0, 3)),
      Paint()
        ..color = const Color(0x1F211B19)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawPath(outline, Paint()..color = AppColors.surface);
    canvas.drawPath(
      outline,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = AppColors.border,
    );
  }

  @override
  bool shouldRepaint(_BubblePainter oldDelegate) =>
      tailWidth != oldDelegate.tailWidth ||
      radius != oldDelegate.radius ||
      tailFromBottom != oldDelegate.tailFromBottom;
}
