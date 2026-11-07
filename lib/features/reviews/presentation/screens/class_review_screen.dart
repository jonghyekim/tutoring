import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:tutoring/core/router/app_routes.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/core/widgets/app_responsive_scaffold.dart';

/// Placeholder for the 10_Class_Review screen; the real list is the next step.
class ClassReviewScreen extends StatelessWidget {
  const ClassReviewScreen({super.key, required this.classId});

  final String classId;

  @override
  Widget build(BuildContext context) => AppResponsiveScaffold(
    leading: IconButton(
      tooltip: '돌아가기',
      onPressed:
          () =>
              context.canPop()
                  ? context.pop()
                  : context.go(AppRoutes.classDetail(classId)),
      icon: const Icon(Icons.arrow_back),
    ),
    title: const Text('오답 노트'),
    body: const Center(
      child: Text(
        '복습 목록은 다음 단계에서 준비돼요.',
        style: TextStyle(color: AppColors.textSecondary),
      ),
    ),
  );
}
