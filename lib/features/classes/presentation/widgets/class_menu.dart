import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:tutoring/core/router/app_routes.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/core/theme/app_tokens.dart';
import 'package:tutoring/core/widgets/app_menu_tile.dart';
import 'package:tutoring/core/widgets/app_responsive_scaffold.dart';
import 'package:tutoring/features/classes/domain/entities/study_class.dart';

/// Destinations inside a class. Screens pass the one they show so the menu
/// highlights it.
enum ClassMenuItem { home, notes, quizzes, review }

/// Class menu for students. Give it to `AppResponsiveScaffold.menu`; it is a
/// drawer on mobile and tablet and a sidebar on desktop.
class StudentClassMenu extends StatelessWidget {
  const StudentClassMenu({
    super.key,
    required this.studyClass,
    required this.selected,
  });

  final StudyClass studyClass;
  final ClassMenuItem selected;

  @override
  Widget build(BuildContext context) => _MenuFrame(
    title: studyClass.title,
    subtitle: '${studyClass.memberCount}명 참여 중',
    items: [
      AppMenuTile(
        icon: Icons.home_outlined,
        label: '클래스 홈',
        selected: selected == ClassMenuItem.home,
        onTap:
            () => _navigate(
              context,
              current: selected,
              target: ClassMenuItem.home,
              path: AppRoutes.classDetail(studyClass.id),
            ),
      ),
      AppMenuTile(
        icon: Icons.article_outlined,
        label: '학습 노트',
        selected: selected == ClassMenuItem.notes,
        onTap:
            () => _navigate(
              context,
              current: selected,
              target: ClassMenuItem.notes,
              path: AppRoutes.classNotes(studyClass.id),
            ),
      ),
      AppMenuTile(
        icon: Icons.quiz_outlined,
        label: '퀴즈',
        selected: selected == ClassMenuItem.quizzes,
        onTap:
            () => _navigate(
              context,
              current: selected,
              target: ClassMenuItem.quizzes,
              path: AppRoutes.tuteeQuizzes(studyClass.id),
            ),
      ),
      AppMenuTile(
        icon: Icons.replay_outlined,
        label: '복습',
        selected: selected == ClassMenuItem.review,
        onTap:
            () => _navigate(
              context,
              current: selected,
              target: ClassMenuItem.review,
              path: AppRoutes.classReview(studyClass.id),
            ),
      ),
    ],
    footer: [
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.coralSoft,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '참여 코드',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
            ),
            const SizedBox(height: 4),
            SelectableText(
              studyClass.inviteCode,
              style: const TextStyle(
                color: AppColors.homeBrown,
                fontWeight: FontWeight.w800,
                letterSpacing: 1,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.sm),
      const _BackToClassesButton(),
    ],
  );
}

/// Class menu for the tutor who owns the class.
class TutorClassMenu extends StatelessWidget {
  const TutorClassMenu({
    super.key,
    required this.studyClass,
    required this.selected,
  });

  final StudyClass studyClass;
  final ClassMenuItem selected;

  @override
  Widget build(BuildContext context) => _MenuFrame(
    title: studyClass.title,
    items: [
      AppMenuTile(
        icon: Icons.home_outlined,
        label: '홈',
        selected: selected == ClassMenuItem.home,
        onTap:
            () => _navigate(
              context,
              current: selected,
              target: ClassMenuItem.home,
              path: AppRoutes.classDetail(studyClass.id),
            ),
      ),
      AppMenuTile(
        icon: Icons.article_outlined,
        label: '노트',
        selected: selected == ClassMenuItem.notes,
        onTap:
            () => _navigate(
              context,
              current: selected,
              target: ClassMenuItem.notes,
              path: AppRoutes.tutorNotes(studyClass.id),
            ),
      ),
      AppMenuTile(
        icon: Icons.quiz_outlined,
        label: '퀴즈',
        selected: selected == ClassMenuItem.quizzes,
        onTap:
            () => _navigate(
              context,
              current: selected,
              target: ClassMenuItem.quizzes,
              path: AppRoutes.tutorQuizzes(studyClass.id),
            ),
      ),
      AppMenuTile(
        icon: Icons.people_outline,
        label: '참여자',
        subtitle: '준비 중',
        onTap:
            () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('참여자 관리는 아직 준비 중이에요.')),
            ),
      ),
    ],
    footer: const [_BackToClassesButton()],
  );
}

/// Shared frame: optional close button (drawer only), class title, entries,
/// then the footer pinned to the bottom.
class _MenuFrame extends StatelessWidget {
  const _MenuFrame({
    required this.title,
    required this.items,
    required this.footer,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final List<Widget> items;
  final List<Widget> footer;

  @override
  Widget build(BuildContext context) {
    final isDrawer = AppResponsiveScaffold.isMenuDrawer(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isDrawer) ...[
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  tooltip: '메뉴 닫기',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.homeInk,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 5),
              Text(
                subtitle!,
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            ...items,
            const Spacer(),
            ...footer,
          ],
        ),
      ),
    );
  }
}

class _BackToClassesButton extends StatelessWidget {
  const _BackToClassesButton();

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: () => context.go(AppRoutes.home),
    icon: const Icon(Icons.arrow_back),
    label: const Text('내 클래스 목록'),
  );
}

/// Closes the drawer (if any) and moves to [target].
///
/// From the class home other screens are pushed so their back arrow returns
/// here; between sibling screens the route is replaced so the stack does not
/// grow; the class home itself resets the class stack.
void _navigate(
  BuildContext context, {
  required ClassMenuItem current,
  required ClassMenuItem target,
  required String path,
}) {
  AppResponsiveScaffold.closeMenu(context);
  if (target == current) return;
  if (target == ClassMenuItem.home) {
    context.go(path);
  } else if (current == ClassMenuItem.home) {
    context.push(path);
  } else {
    context.pushReplacement(path);
  }
}
