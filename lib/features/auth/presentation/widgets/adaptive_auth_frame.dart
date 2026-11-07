import 'package:flutter/material.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/core/theme/app_tokens.dart';

/// Keeps the mobile auth composition readable on wide browser viewports.
class AdaptiveAuthFrame extends StatelessWidget {
  const AdaptiveAuthFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (AppBreakpoints.of(constraints.maxWidth) == ScreenType.mobile) {
          return child;
        }
        return ColoredBox(
          color: AppColors.softGray,
          child: Center(
            child: Container(
              width: 430,
              constraints: BoxConstraints(
                maxHeight: constraints.maxHeight,
              ),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(34),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x1A1F1A17),
                    offset: Offset(0, 18),
                    blurRadius: 40,
                  ),
                ],
              ),
              child: child,
            ),
          ),
        );
      },
    );
  }
}
