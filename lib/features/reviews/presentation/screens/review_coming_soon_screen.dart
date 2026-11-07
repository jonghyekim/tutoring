import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:tutoring/core/router/app_routes.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/core/widgets/app_responsive_scaffold.dart';

/// Placeholder for review screens that a later step builds (detail, session).
class ReviewComingSoonScreen extends StatelessWidget {
  const ReviewComingSoonScreen({
    super.key,
    required this.classId,
    required this.title,
  });

  final String classId;
  final String title;

  @override
  Widget build(BuildContext context) => AppResponsiveScaffold(
    leading: IconButton(
      tooltip: '돌아가기',
      onPressed:
          () =>
              context.canPop()
                  ? context.pop()
                  : context.go(AppRoutes.classReview(classId)),
      icon: const Icon(Icons.arrow_back),
    ),
    title: Text(title),
    body: const Center(
      child: Text(
        '이 화면은 다음 단계에서 준비돼요.',
        style: TextStyle(color: AppColors.textSecondary),
      ),
    ),
  );
}
