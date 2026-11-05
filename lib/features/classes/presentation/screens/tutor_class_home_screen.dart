import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:tutoring/core/router/app_routes.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/core/theme/app_tokens.dart';
import 'package:tutoring/features/classes/domain/entities/study_class.dart';
import 'package:tutoring/features/notes/domain/entities/note_status.dart';
import 'package:tutoring/features/notes/domain/entities/study_note.dart';
import 'package:tutoring/features/notes/presentation/controllers/note_providers.dart';
import 'package:tutoring/features/quizzes/domain/entities/quiz_attempt.dart';
import 'package:tutoring/features/quizzes/domain/entities/study_quiz.dart';
import 'package:tutoring/features/quizzes/presentation/controllers/quiz_providers.dart';

class TutorClassHomeScreen extends ConsumerWidget {
  const TutorClassHomeScreen({super.key, required this.studyClass});

  final StudyClass studyClass;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notes = ref.watch(allNotesProvider(studyClass.id));
    return Scaffold(
      backgroundColor: AppColors.background,
      drawer: _TutorDrawer(studyClass: studyClass),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.xs,
            AppSpacing.xl,
            72,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _TutorHeader(title: studyClass.title),
                  const SizedBox(height: AppSpacing.lg),
                  _ClassIdentity(studyClass: studyClass),
                  const SizedBox(height: AppSpacing.lg),
                  _InviteCodeCard(studyClass: studyClass),
                  const SizedBox(height: AppSpacing.xxl),
                  notes.when(
                    loading: () => const Center(
                      child: CircularProgressIndicator(color: AppColors.coral),
                    ),
                    error: (_, _) => _LoadError(
                      onRetry: () => ref.invalidate(allNotesProvider(studyClass.id)),
                    ),
                    data: (items) => _TutorDashboard(
                      studyClass: studyClass,
                      notes: items,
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

class _TutorHeader extends StatelessWidget {
  const _TutorHeader({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 52,
    child: Row(
      children: [
        Builder(
          builder: (context) => IconButton(
            tooltip: '클래스 메뉴',
            onPressed: () => Scaffold.of(context).openDrawer(),
            icon: const Icon(Icons.menu),
          ),
        ),
        Expanded(
          child: Text(
            title,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.homeInk,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 48),
      ],
    ),
  );
}

class _ClassIdentity extends StatelessWidget {
  const _ClassIdentity({required this.studyClass});
  final StudyClass studyClass;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const Text(
        'TUTOR CLASS',
        style: TextStyle(
          color: AppColors.coralDark,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.2,
        ),
      ),
      const SizedBox(height: 8),
      Text(
        studyClass.description.isEmpty
            ? '튜티와 함께 학습할 자료를 준비해보세요.'
            : studyClass.description,
        textAlign: TextAlign.center,
        style: const TextStyle(color: AppColors.textSecondary, fontSize: 15),
      ),
      const SizedBox(height: 6),
      Text(
        'Tutor · ${studyClass.tutorName}',
        style: const TextStyle(
          color: AppColors.homeBrown,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    ],
  );
}

class _TutorDashboard extends StatelessWidget {
  const _TutorDashboard({required this.studyClass, required this.notes});
  final StudyClass studyClass;
  final List<StudyNote> notes;

  @override
  Widget build(BuildContext context) {
    final drafts = notes
        .where((note) => note.status == NoteStatus.draft)
        .toList(growable: false)
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final recentDraft = drafts.isEmpty ? null : drafts.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 700;
            final overview = _OverviewCard(
              noteCount: notes.length,
              studentCount:
                  (studyClass.memberCount - 1).clamp(0, 999).toInt(),
              onCreate: () => context.push(AppRoutes.newTutorNote(studyClass.id)),
            );
            final recent = _RecentDraftCard(
              note: recentDraft,
              onOpen: recentDraft == null
                  ? null
                  : () => context.push(
                        AppRoutes.editTutorNote(studyClass.id, recentDraft.id),
                      ),
            );
            if (compact) {
              return Column(children: [overview, const SizedBox(height: 18), recent]);
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: overview),
                const SizedBox(width: 20),
                Expanded(child: recent),
              ],
            );
          },
        ),
        const SizedBox(height: AppSpacing.xxl),
        Row(
          children: [
            const Expanded(
              child: Text(
                '최근 노트',
                style: TextStyle(
                  color: AppColors.homeInk,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            TextButton(
              onPressed: () => context.push(AppRoutes.tutorNotes(studyClass.id)),
              child: const Text('전체 관리'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _RecentNotes(notes: notes, classId: studyClass.id),
        const SizedBox(height: AppSpacing.xxl),
        const Text(
          '학습 현황',
          style: TextStyle(
            color: AppColors.homeInk,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 10),
        _LearningProgress(classId: studyClass.id),
      ],
    );
  }
}

class _InviteCodeCard extends StatelessWidget {
  const _InviteCodeCard({required this.studyClass});

  final StudyClass studyClass;

  String get _shareText =>
      'StudyTogether의 ${studyClass.title} 클래스에 참여해 주세요!\n'
      '클래스 코드: ${studyClass.inviteCode}';

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(22, 18, 18, 18),
        decoration: _cardDecoration(),
        child: Wrap(
          spacing: 16,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Icon(Icons.key_outlined, color: AppColors.coralDark),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  '클래스 참여 코드',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                SelectableText(
                  studyClass.inviteCode,
                  style: const TextStyle(
                    color: AppColors.homeInk,
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2,
                  ),
                ),
              ],
            ),
            OutlinedButton.icon(
              onPressed: () async {
                await Clipboard.setData(
                  ClipboardData(text: studyClass.inviteCode),
                );
                if (context.mounted) _notice(context, '클래스 코드를 복사했어요.');
              },
              icon: const Icon(Icons.copy_outlined, size: 18),
              label: const Text('복사'),
            ),
            FilledButton.icon(
              onPressed: () async {
                final box = context.findRenderObject() as RenderBox?;
                await Share.share(
                  _shareText,
                  subject: '${studyClass.title} 클래스 초대',
                  sharePositionOrigin: box == null
                      ? null
                      : box.localToGlobal(Offset.zero) & box.size,
                );
              },
              icon: const Icon(Icons.ios_share, size: 18),
              label: const Text('공유'),
            ),
          ],
        ),
      );
}

class _OverviewCard extends StatelessWidget {
  const _OverviewCard({
    required this.noteCount,
    required this.studentCount,
    required this.onCreate,
  });
  final int noteCount;
  final int studentCount;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(26),
    decoration: _cardDecoration(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '수업 준비',
          style: TextStyle(color: AppColors.coralDark, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            _Metric(value: '$noteCount', label: '노트'),
            const SizedBox(width: 34),
            _Metric(value: '$studentCount', label: '참여 학생'),
          ],
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: onCreate,
          icon: const Icon(Icons.add),
          label: const Text('새 노트 작성'),
        ),
      ],
    ),
  );
}

class _Metric extends StatelessWidget {
  const _Metric({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        value,
        style: const TextStyle(
          color: AppColors.homeInk,
          fontSize: 30,
          fontWeight: FontWeight.w800,
        ),
      ),
      Text(label, style: const TextStyle(color: AppColors.textSecondary)),
    ],
  );
}

class _RecentDraftCard extends StatelessWidget {
  const _RecentDraftCard({required this.note, required this.onOpen});
  final StudyNote? note;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(26),
    decoration: _cardDecoration(),
    child: note == null
        ? const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('최근 작업', style: TextStyle(fontWeight: FontWeight.w800)),
              SizedBox(height: 18),
              Text(
                '작성 중인 Draft가 없어요.\n새 노트를 만들어 수업을 준비해보세요.',
                style: TextStyle(color: AppColors.textSecondary, height: 1.6),
              ),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('최근 작업', style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 14),
              Text(note!.weekLabel, style: const TextStyle(color: AppColors.coralDark)),
              const SizedBox(height: 5),
              Text(
                note!.title,
                style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 5),
              Text(
                '작성 중 · ${_relativeTime(note!.updatedAt)}',
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 18),
              OutlinedButton(onPressed: onOpen, child: const Text('이어서 작성')),
            ],
          ),
  );
}

class _RecentNotes extends StatelessWidget {
  const _RecentNotes({required this.notes, required this.classId});
  final List<StudyNote> notes;
  final String classId;

  @override
  Widget build(BuildContext context) {
    if (notes.isEmpty) {
      return const _PlainEmpty(text: '아직 작성한 노트가 없어요.');
    }
    return Container(
      decoration: _cardDecoration(),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var index = 0; index < notes.take(3).length; index++) ...[
            ListTile(
              leading: Text(notes[index].weekLabel),
              title: Text(notes[index].title),
              subtitle: Text(
                notes[index].status == NoteStatus.published ? '게시됨' : '작성 중',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push(
                AppRoutes.editTutorNote(classId, notes[index].id),
              ),
            ),
            if (index != notes.take(3).length - 1) const Divider(height: 1),
          ],
        ],
      ),
    );
  }
}

class _LearningEmptyState extends StatelessWidget {
  const _LearningEmptyState();

  @override
  Widget build(BuildContext context) => const _PlainEmpty(
    text: '아직 학습 기록이 없어요.\n튜티가 학습을 시작하면 여기에서 진행 상황을 확인할 수 있어요.',
  );
}

class _LearningProgress extends ConsumerWidget {
  const _LearningProgress({required this.classId});

  final String classId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final attempts = ref.watch(classQuizAttemptsProvider(classId));
    final quizzes = ref.watch(publishedQuizzesProvider(classId));
    if (attempts.isLoading || quizzes.isLoading) {
      return const _PlainEmpty(text: '학습 기록을 불러오는 중이에요.');
    }
    if (attempts.hasError || quizzes.hasError) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: _cardDecoration(),
        child: Row(
          children: [
            const Expanded(child: Text('학습 현황을 불러오지 못했어요.')),
            TextButton(
              onPressed: () {
                ref.invalidate(classQuizAttemptsProvider(classId));
                ref.invalidate(publishedQuizzesProvider(classId));
              },
              child: const Text('다시 시도'),
            ),
          ],
        ),
      );
    }
    final items = attempts.valueOrNull ?? const <QuizAttempt>[];
    if (items.isEmpty) return const _LearningEmptyState();
    final quizItems = quizzes.valueOrNull ?? const <StudyQuiz>[];
    final quizById = {for (final quiz in quizItems) quiz.id: quiz};
    final learners = items.map((item) => item.userId).toSet().length;
    final totalAnswers = items.fold<int>(0, (sum, item) => sum + item.totalQuestions);
    final correctAnswers = items.fold<int>(0, (sum, item) => sum + item.correctCount);
    final understanding = totalAnswers == 0
        ? 0
        : (correctAnswers * 100 / totalAnswers).round();

    return Container(
      decoration: _cardDecoration(),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(22),
            child: Row(
              children: [
                Expanded(child: _Metric(value: '$learners', label: '학습한 학생')),
                Expanded(child: _Metric(value: '${items.length}', label: '완료 기록')),
                Expanded(child: _Metric(value: '$understanding%', label: '평균 이해도')),
              ],
            ),
          ),
          const Divider(height: 1),
          for (var index = 0; index < items.take(5).length; index++) ...[
            _AttemptTile(
              attempt: items[index],
              quiz: quizById[items[index].quizId],
            ),
            if (index != items.take(5).length - 1) const Divider(height: 1),
          ],
        ],
      ),
    );
  }
}

class _AttemptTile extends StatelessWidget {
  const _AttemptTile({required this.attempt, required this.quiz});

  final QuizAttempt attempt;
  final StudyQuiz? quiz;

  @override
  Widget build(BuildContext context) {
    final shortUserId = attempt.userId.length <= 8
        ? attempt.userId
        : attempt.userId.substring(0, 8);
    final isQuickCheck = attempt.noteId != null;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 5),
      leading: CircleAvatar(
        backgroundColor: AppColors.sage.withValues(alpha: 0.25),
        child: const Icon(Icons.person_outline, color: AppColors.homeInk),
      ),
      title: Text(
        quiz?.title ?? (isQuickCheck ? '노트 Quick Check' : '퀴즈'),
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        '학생 $shortUserId · ${isQuickCheck ? 'Quick Check' : '전체 퀴즈'} · '
        '${_completedTime(attempt.completedAt)}',
      ),
      trailing: Text(
        '${attempt.correctCount}/${attempt.totalQuestions}',
        style: const TextStyle(
          color: AppColors.coralDark,
          fontSize: 16,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _PlainEmpty extends StatelessWidget {
  const _PlainEmpty({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(28),
    decoration: _cardDecoration(),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(color: AppColors.textSecondary, height: 1.6),
    ),
  );
}

class _TutorDrawer extends StatelessWidget {
  const _TutorDrawer({required this.studyClass});
  final StudyClass studyClass;

  @override
  Widget build(BuildContext context) => Drawer(
    backgroundColor: AppColors.background,
    child: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              studyClass.title,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 24),
            ListTile(
              leading: const Icon(Icons.home_outlined),
              title: const Text('홈'),
              selected: true,
              onTap: () => Navigator.pop(context),
            ),
            ListTile(
              leading: const Icon(Icons.article_outlined),
              title: const Text('노트'),
              onTap: () {
                Navigator.pop(context);
                context.push(AppRoutes.tutorNotes(studyClass.id));
              },
            ),
            ListTile(
              leading: const Icon(Icons.quiz_outlined),
              title: const Text('퀴즈'),
              onTap: () {
                Navigator.pop(context);
                context.push(AppRoutes.tutorQuizzes(studyClass.id));
              },
            ),
            ListTile(
              leading: const Icon(Icons.people_outline),
              title: const Text('참여자'),
              subtitle: const Text('준비 중'),
              onTap: () => _notice(context, '참여자 관리는 아직 준비 중이에요.'),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: () => context.go(AppRoutes.home),
              icon: const Icon(Icons.arrow_back),
              label: const Text('내 클래스 목록'),
            ),
          ],
        ),
      ),
    ),
  );
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: TextButton(onPressed: onRetry, child: const Text('다시 불러오기')),
  );
}

BoxDecoration _cardDecoration() => BoxDecoration(
  color: Colors.white,
  border: Border.all(color: AppColors.border),
  borderRadius: BorderRadius.circular(16),
);

String _relativeTime(DateTime time) {
  final difference = DateTime.now().difference(time);
  if (difference.inMinutes < 1) return '방금 수정';
  if (difference.inHours < 1) return '${difference.inMinutes}분 전 수정';
  if (difference.inDays < 1) return '${difference.inHours}시간 전 수정';
  return '${difference.inDays}일 전 수정';
}

String _completedTime(DateTime time) {
  final difference = DateTime.now().difference(time);
  if (difference.inMinutes < 1) return '방금 완료';
  if (difference.inHours < 1) return '${difference.inMinutes}분 전';
  if (difference.inDays < 1) return '${difference.inHours}시간 전';
  if (difference.inDays < 7) return '${difference.inDays}일 전';
  return '${time.month}/${time.day}';
}

void _notice(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}
