import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:tutoring/core/router/app_routes.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/features/auth/domain/entities/user_role.dart';
import 'package:tutoring/features/auth/presentation/controllers/auth_providers.dart';
import 'package:tutoring/features/classes/domain/entities/study_class.dart';
import 'package:tutoring/features/classes/presentation/controllers/class_providers.dart';
import 'package:tutoring/features/notes/domain/entities/study_note.dart';
import 'package:tutoring/features/notes/presentation/controllers/note_providers.dart';
import 'package:tutoring/features/classes/presentation/screens/tutor_class_home_screen.dart';

const _classAssetRoot = 'assets/images/classes';

class ClassHomeScreen extends ConsumerWidget {
  const ClassHomeScreen({super.key, required this.classId});

  final String classId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).asData?.value;
    final profile = user == null ? null : ref.watch(userProfileProvider(user.uid));
    final role = profile?.asData?.value?.role;
    final studyClass = ref.watch(studyClassProvider(classId));
    final notes = ref.watch(publishedNotesProvider(classId));
    if (profile?.isLoading ?? false) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(child: CircularProgressIndicator(color: AppColors.coral)),
      );
    }
    return studyClass.when(
      loading: () => const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(child: CircularProgressIndicator(color: AppColors.coral)),
      ),
      error: (_, _) => Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(backgroundColor: AppColors.background),
        body: Center(
          child: FilledButton(
            onPressed: () => ref.invalidate(studyClassProvider(classId)),
            child: const Text('다시 불러오기'),
          ),
        ),
      ),
      data: (value) => value == null
          ? const Scaffold(
              backgroundColor: AppColors.background,
              body: Center(child: Text('클래스를 찾을 수 없어요.')),
            )
          : role == UserRole.tutor && user?.uid == value.tutorId
              ? TutorClassHomeScreen(studyClass: value)
              : _ClassHomeContent(studyClass: value, notes: notes),
    );
  }
}

class _ClassHomeContent extends StatelessWidget {
  const _ClassHomeContent({required this.studyClass, required this.notes});

  final StudyClass studyClass;
  final AsyncValue<List<StudyNote>> notes;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      drawer: _ClassDrawer(studyClass: studyClass),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 72),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _ClassAppBar(title: studyClass.title),
                  const SizedBox(height: 16),
                  _ClassIntro(studyClass: studyClass),
                  const SizedBox(height: 30),
                  _LearningHero(studyClass: studyClass, notes: notes),
                  const SizedBox(height: 30),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final compact = constraints.maxWidth < 720;
                      final recentNotes = _RecentNotes(
                        classId: studyClass.id,
                        notes: notes,
                      );
                      final tasks = _ActivityTasks(classId: studyClass.id);
                      if (compact) {
                        return Column(
                          children: [
                            recentNotes,
                            const SizedBox(height: 24),
                            tasks,
                          ],
                        );
                      }
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 7, child: recentNotes),
                          const SizedBox(width: 24),
                          Expanded(flex: 5, child: tasks),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 96),
                  const Text(
                    'StudyTogether · 조용하고 차분한 학술 서재 환경',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                    ),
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

class _ClassAppBar extends StatelessWidget {
  const _ClassAppBar({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: Row(
        children: [
          Builder(
            builder: (context) => IconButton(
              tooltip: '클래스 메뉴',
              onPressed: () => Scaffold.of(context).openDrawer(),
              icon: SvgPicture.asset('$_classAssetRoot/menu.svg', width: 18),
            ),
          ),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.homeInk,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          IconButton(
            tooltip: '더보기',
            onPressed: () => _message(context, '클래스 설정은 다음 단계에서 연결할게요.'),
            icon: SvgPicture.asset('$_classAssetRoot/more.svg', height: 17),
          ),
        ],
      ),
    );
  }
}

class _ClassIntro extends StatelessWidget {
  const _ClassIntro({required this.studyClass});

  final StudyClass studyClass;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
          decoration: BoxDecoration(
            color: AppColors.coralSoft,
            border: Border.all(color: AppColors.border),
            borderRadius: BorderRadius.circular(99),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircleAvatar(
                radius: 4,
                backgroundColor: AppColors.homeSageDark,
              ),
              const SizedBox(width: 8),
              Text(
                'Tutor · ${studyClass.tutorName}',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          studyClass.description.isEmpty
              ? '함께 배우고 기록하는 스터디 클래스입니다.'
              : studyClass.description,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 15,
          ),
        ),
      ],
    );
  }
}

class _LearningHero extends StatelessWidget {
  const _LearningHero({required this.studyClass, required this.notes});

  final StudyClass studyClass;
  final AsyncValue<List<StudyNote>> notes;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x10211B19),
            blurRadius: 24,
            offset: Offset(0, 8),
          ),
        ],
      ),
      foregroundDecoration: const BoxDecoration(
        border: Border(left: BorderSide(color: AppColors.coral, width: 4)),
        borderRadius: BorderRadius.all(Radius.circular(16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _Pill(label: '현재 학습', coral: true),
              const SizedBox(width: 8),
              SvgPicture.asset('$_classAssetRoot/clock.svg', width: 13),
              const SizedBox(width: 4),
              const Text(
                '최근 학습',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
              ),
              const Spacer(),
              if (MediaQuery.sizeOf(context).width >= 500)
                const _Pill(label: '학습 중인 세션'),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            studyClass.recentTopic,
            style: const TextStyle(
              color: AppColors.homeInk,
              fontSize: 30,
              height: 1.25,
              fontWeight: FontWeight.w800,
              letterSpacing: -.7,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            '학습 노트를 만들고 핵심 개념을 함께 정리해 보세요.',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 16),
          ),
          const SizedBox(height: 26),
          Row(
            children: [
              const Text(
                '학습 달성도',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
              const Spacer(),
              Text(
                '진행률 ${studyClass.progressPercent}%',
                style: const TextStyle(
                  color: AppColors.homeBrown,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: studyClass.progress,
              minHeight: 9,
              color: AppColors.coral,
              backgroundColor: AppColors.homeCream,
            ),
          ),
          const SizedBox(height: 28),
          FilledButton.icon(
            onPressed: () {
              final noteItems = notes.asData?.value ?? const <StudyNote>[];
              final latest = noteItems.isEmpty ? null : noteItems.first;
              context.push(
                latest == null
                    ? AppRoutes.classNotes(studyClass.id)
                    : AppRoutes.noteReader(studyClass.id, latest.id),
              );
            },
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.coral,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: SvgPicture.asset('$_classAssetRoot/arrow_white.svg', width: 12),
            label: const Text('학습 시작하기'),
          ),
        ],
      ),
    );
  }
}

class _RecentNotes extends StatelessWidget {
  const _RecentNotes({required this.classId, required this.notes});

  final String classId;
  final AsyncValue<List<StudyNote>> notes;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle(asset: '$_classAssetRoot/notes.svg', title: '최근 노트'),
        const SizedBox(height: 14),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: AppColors.border),
            borderRadius: BorderRadius.circular(16),
          ),
          child: notes.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(28),
              child: Center(
                child: CircularProgressIndicator(color: AppColors.coral),
              ),
            ),
            error: (_, _) => Padding(
              padding: const EdgeInsets.all(28),
              child: TextButton(
                onPressed: () => context.push(AppRoutes.classNotes(classId)),
                child: const Text('노트 목록에서 다시 시도'),
              ),
            ),
            data: (items) => items.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(28),
                  child: Column(
                    children: [
                      Icon(
                        Icons.menu_book_outlined,
                        color: AppColors.textFaint,
                        size: 32,
                      ),
                      SizedBox(height: 10),
                      Text(
                        '아직 등록된 학습 노트가 없어요.',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                )
              : Column(
                  children: [
                    for (final note in items.take(3)) ...[
                      _NoteRow(
                        note: note,
                        onTap: () => context.push(
                          AppRoutes.noteReader(classId, note.id),
                        ),
                      ),
                      if (note != items.take(3).last)
                        const Divider(height: 1, color: AppColors.homeDivider),
                    ],
                    const Divider(height: 1, color: AppColors.homeDivider),
                    TextButton(
                      onPressed: () => context.push(AppRoutes.classNotes(classId)),
                      child: const Text('전체 노트 보기'),
                    ),
                  ],
                ),
          ),
        ),
      ],
    );
  }
}

class _NoteRow extends StatelessWidget {
  const _NoteRow({required this.note, required this.onTap});

  final StudyNote note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      leading: _Pill(label: note.weekLabel, coral: true),
      title: Text(note.title),
      subtitle: Text(note.summary),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}

class _ActivityTasks extends StatelessWidget {
  const _ActivityTasks({required this.classId});

  final String classId;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionTitle(asset: '$_classAssetRoot/tasks.svg', title: '활동 과제'),
        const SizedBox(height: 14),
        _TaskCard(
          asset: '$_classAssetRoot/quiz.svg',
          label: '퀴즈',
          text: '배운 내용을 퀴즈로 확인해보세요.',
          color: AppColors.coral,
          onTap: () => context.push(AppRoutes.tuteeQuizzes(classId)),
        ),
        const SizedBox(height: 14),
        _TaskCard(
          asset: '$_classAssetRoot/review.svg',
          label: '복습',
          text: '복습할 문제가 생기면 여기에 표시돼요.',
          color: AppColors.homeSageDark,
          onTap: () => _message(context, '복습 기능은 다음 단계에서 연결할게요.'),
        ),
      ],
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({
    required this.asset,
    required this.label,
    required this.text,
    required this.color,
    required this.onTap,
  });

  final String asset;
  final String label;
  final String text;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Ink(
        padding: const EdgeInsets.all(17),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SvgPicture.asset(asset, width: 17, height: 17),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                CircleAvatar(radius: 5, backgroundColor: color),
              ],
            ),
            const SizedBox(height: 18),
            Text(text, style: const TextStyle(color: AppColors.homeInk)),
            const SizedBox(height: 14),
            const Divider(height: 1, color: AppColors.homeCream),
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  '$label 보기',
                  style: TextStyle(color: color, fontSize: 12),
                ),
                const Spacer(),
                Icon(Icons.arrow_forward, size: 16, color: color),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.asset, required this.title});

  final String asset;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SvgPicture.asset(asset, width: 20, height: 20),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            color: AppColors.homeInk,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, this.coral = false});

  final String label;
  final bool coral;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: coral ? AppColors.coralSoft : AppColors.sage,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: coral ? AppColors.homeBrown : AppColors.sageDark,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _ClassDrawer extends StatelessWidget {
  const _ClassDrawer({required this.studyClass});

  final StudyClass studyClass;

  @override
  Widget build(BuildContext context) {
    return Drawer(
      backgroundColor: AppColors.background,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              IconButton(
                alignment: Alignment.centerLeft,
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
              const SizedBox(height: 12),
              Text(
                studyClass.title,
                style: const TextStyle(
                  color: AppColors.homeInk,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                '${studyClass.memberCount}명 참여 중',
                style: const TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 24),
              ListTile(
                leading: const Icon(Icons.home_outlined),
                title: const Text('클래스 홈'),
                selected: true,
                selectedColor: AppColors.homeBrown,
                onTap: () => Navigator.pop(context),
              ),
              ListTile(
                leading: const Icon(Icons.article_outlined),
                title: const Text('학습 노트'),
                onTap: () {
                  Navigator.pop(context);
                  context.push(AppRoutes.classNotes(studyClass.id));
                },
              ),
              ListTile(
                leading: const Icon(Icons.quiz_outlined),
                title: const Text('퀴즈'),
                onTap: () {
                  Navigator.pop(context);
                  context.push(AppRoutes.tuteeQuizzes(studyClass.id));
                },
              ),
              const Spacer(),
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
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                      ),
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
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: () => context.go('/home'),
                icon: const Icon(Icons.arrow_back),
                label: const Text('내 클래스 목록'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void _message(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}
