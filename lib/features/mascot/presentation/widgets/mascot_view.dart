import 'package:flutter/material.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/core/theme/app_tokens.dart';
import 'package:tutoring/features/mascot/presentation/controllers/mascot_controller.dart';

/// The character of [controller], filling the space it is given.
///
/// While the character's script downloads it shows a spinner; where the
/// character cannot be drawn (anything but web) or loading failed it shows
/// a short notice instead.
///
/// With [compact] it shows the character or nothing: no spinner and no
/// notice, for a small character in a corner of a screen.
class MascotView extends StatelessWidget {
  const MascotView({super.key, required this.controller, this.compact = false});

  final MascotController controller;
  final bool compact;

  static const loadingKey = Key('mascot-loading');
  static const unsupportedKey = Key('mascot-unsupported');
  static const failedKey = Key('mascot-failed');

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (compact) {
          return switch (controller.status) {
            MascotStatus.unsupported ||
            MascotStatus.failed => const SizedBox.shrink(),
            MascotStatus.loading ||
            MascotStatus.ready => controller.engine.buildView(context),
          };
        }
        switch (controller.status) {
          case MascotStatus.unsupported:
            return const _Notice(
              key: unsupportedKey,
              icon: Icons.desktop_windows_outlined,
              text: '캐릭터는 웹 브라우저에서만 볼 수 있어요.',
            );
          case MascotStatus.failed:
            return const _Notice(
              key: failedKey,
              icon: Icons.error_outline,
              text: '캐릭터를 불러오지 못했어요.\n페이지를 새로 고쳐 주세요.',
            );
          case MascotStatus.loading:
          case MascotStatus.ready:
            return Stack(
              fit: StackFit.expand,
              children: [
                controller.engine.buildView(context),
                if (controller.status == MascotStatus.loading)
                  const Center(
                    key: loadingKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 28,
                          height: 28,
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            color: AppColors.coral,
                          ),
                        ),
                        SizedBox(height: AppSpacing.sm),
                        Text(
                          '캐릭터를 불러오는 중…',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            );
        }
      },
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: AppColors.textFaint, size: 32),
            const SizedBox(height: AppSpacing.sm),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 14,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
