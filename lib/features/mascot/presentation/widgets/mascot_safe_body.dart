import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tutoring/core/theme/app_tokens.dart';
import 'package:tutoring/features/mascot/presentation/controllers/mascot_providers.dart';
import 'package:tutoring/features/mascot/presentation/widgets/mascot_corner.dart';

/// Keeps a centered page clear of the mascot in the corner.
///
/// For a screen that shows a [MascotCorner] over content that is centered
/// in the page (the quiz and review result), where the mascot talks right
/// away. While the mascot is shown, the [child] is centered in the space
/// above the mascot and its bubble, and scrolls when that space is too
/// small. Without the mascot the [child] is returned as it is.
class MascotSafeBody extends ConsumerWidget {
  const MascotSafeBody({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(mascotShownProvider)) return child;
    final reserved = MascotCorner.talkingHeight(context.screenType);
    return LayoutBuilder(
      builder:
          (context, constraints) => SingleChildScrollView(
            padding: EdgeInsets.only(bottom: reserved),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: math.max(0, constraints.maxHeight - reserved),
              ),
              child: child,
            ),
          ),
    );
  }
}
