import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:tutoring/core/router/app_routes.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/core/theme/app_tokens.dart';
import 'package:tutoring/core/widgets/primary_button.dart';

class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.xxl,
                AppSpacing.screen,
                AppSpacing.xs,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        const TextSpan(text: '함께 공부하고,\n더 깊이 이해하는\n'),
                        TextSpan(
                          text: '나만의 튜터링 공간',
                          style: Theme.of(context).textTheme.headlineMedium
                              ?.copyWith(color: AppColors.coralDark),
                        ),
                      ],
                    ),
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '튜터의 노트와 나의 필기가 만나\n더 효과적인 학습이 시작돼요.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const Expanded(
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: _LearningIllustration(),
                      ),
                    ),
                  ),
                  const _FeatureRow(
                    badge: 'N',
                    title: '튜터가 만든 체계적인 학습 노트',
                    subtitle: '개념부터 문제까지 한 곳에서',
                  ),
                  const SizedBox(height: 12),
                  const _FeatureRow(
                    badge: '✎',
                    title: '나만의 필기로 더 깊은 이해',
                    subtitle: '하이라이트, 메모, 북마크',
                  ),
                  const SizedBox(height: 12),
                  const _FeatureRow(
                    badge: 'Q',
                    title: '노트 속 퀴즈로 바로 확인',
                    subtitle: '틀린 문제는 자동으로 오답노트에',
                  ),
                  const SizedBox(height: 28),
                  PrimaryButton(
                    label: '시작하기  →',
                    height: 50,
                    onPressed: () => context.go(AppRoutes.login),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LearningIllustration extends StatelessWidget {
  const _LearningIllustration();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Image.asset(
        'assets/images/onboarding/student-study.png',
        width: 300,
        height: 220,
        fit: BoxFit.cover,
        alignment: Alignment.center,
        filterQuality: FilterQuality.high,
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({
    required this.badge,
    required this.title,
    required this.subtitle,
  });
  final String badge;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      CircleAvatar(
        radius: 24,
        backgroundColor: AppColors.coralSoft,
        child: Text(badge, style: const TextStyle(color: AppColors.coralDark)),
      ),
      const SizedBox(width: 16),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.labelMedium?.copyWith(fontSize: 15),
            ),
            Text(
              subtitle,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(fontSize: 12),
            ),
          ],
        ),
      ),
    ],
  );
}
