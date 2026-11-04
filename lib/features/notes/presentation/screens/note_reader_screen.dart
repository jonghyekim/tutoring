import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/features/auth/presentation/controllers/auth_providers.dart';
import 'package:tutoring/features/classes/presentation/controllers/class_providers.dart';
import 'package:tutoring/features/notes/domain/entities/note_block.dart';
import 'package:tutoring/features/notes/domain/entities/study_annotation.dart';
import 'package:tutoring/features/notes/domain/entities/study_note.dart';
import 'package:tutoring/features/notes/presentation/controllers/note_providers.dart';

class NoteReaderScreen extends ConsumerWidget {
  const NoteReaderScreen({
    super.key,
    required this.classId,
    required this.noteId,
  });

  final String classId;
  final String noteId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).asData?.value;
    if (user == null) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(child: CircularProgressIndicator(color: AppColors.coral)),
      );
    }
    final key = (classId: classId, noteId: noteId);
    final note = ref.watch(noteProvider(key));
    final blocks = ref.watch(noteBlocksProvider(key));
    final annotations = ref.watch(
      annotationsProvider((userId: user.uid, noteId: noteId)),
    );
    final annotationItems = annotations.asData?.value ?? const <StudyAnnotation>[];
    final bookmark = findBookmark(annotationItems);
    final actionState = ref.watch(annotationControllerProvider);
    final studyClass = ref.watch(studyClassProvider(classId)).asData?.value;

    ref.listen(annotationControllerProvider, (_, next) {
      next.whenOrNull(
        error: (_, _) => ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('개인 학습 기록을 저장하지 못했어요.')),
        ),
      );
    });

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          tooltip: '노트 목록으로 돌아가기',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back),
        ),
        title: Text(
          note.asData?.value?.title ?? '학습 노트',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.homeInk,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: bookmark == null ? '북마크 저장' : '북마크 제거',
            onPressed: actionState.isLoading || !annotations.hasValue
                ? null
                : () => ref
                    .read(annotationControllerProvider.notifier)
                    .toggleBookmark(
                      userId: user.uid,
                      classId: classId,
                      noteId: noteId,
                      bookmark: bookmark,
                    ),
            icon: Icon(
              bookmark == null ? Icons.bookmark_border : Icons.bookmark,
              color: bookmark == null
                  ? AppColors.textSecondary
                  : AppColors.coralDark,
            ),
          ),
          PopupMenuButton<String>(
            tooltip: '더보기',
            onSelected: (value) {
              if (value == 'annotations') {
                _showAnnotationSummary(context, annotationItems);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'annotations',
                child: Text('내 학습 기록 보기'),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          if (annotations.isLoading)
            const LinearProgressIndicator(
              minHeight: 2,
              color: AppColors.coral,
              backgroundColor: AppColors.coralSoft,
            ),
          if (annotations.hasError)
            MaterialBanner(
              content: const Text('내 학습 기록을 불러오지 못했어요.'),
              actions: [
                TextButton(
                  onPressed: () => ref.invalidate(
                    annotationsProvider((userId: user.uid, noteId: noteId)),
                  ),
                  child: const Text('다시 시도'),
                ),
              ],
            ),
          Expanded(
            child: note.when(
              loading: () => const _ReaderLoading(),
              error: (_, _) => _ReaderError(
                onRetry: () => ref.invalidate(noteProvider(key)),
              ),
              data: (studyNote) {
                if (studyNote == null) {
                  return const Center(child: Text('공개된 노트를 찾을 수 없어요.'));
                }
                return blocks.when(
                  loading: () => const _ReaderLoading(),
                  error: (_, _) => _ReaderError(
                    onRetry: () => ref.invalidate(noteBlocksProvider(key)),
                  ),
                  data: (items) => _ReaderDocument(
                    studyNote: studyNote,
                    classTitle: studyClass?.title ?? 'StudyTogether',
                    blocks: items,
                    annotations: annotationItems,
                    userId: user.uid,
                    classId: classId,
                    noteId: noteId,
                    actionDisabled:
                        actionState.isLoading || !annotations.hasValue,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ReaderDocument extends ConsumerWidget {
  const _ReaderDocument({
    required this.studyNote,
    required this.classTitle,
    required this.blocks,
    required this.annotations,
    required this.userId,
    required this.classId,
    required this.noteId,
    required this.actionDisabled,
  });

  final StudyNote studyNote;
  final String classTitle;
  final List<NoteBlock> blocks;
  final List<StudyAnnotation> annotations;
  final String userId;
  final String classId;
  final String noteId;
  final bool actionDisabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final noteMemos = annotations
        .where(
          (annotation) =>
              annotation.type == AnnotationType.memo &&
              annotation.blockId == null,
        )
        .toList(growable: false);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 80),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '$classTitle · Week ${studyNote.week.toString().padLeft(2, '0')}',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                studyNote.title,
                style: const TextStyle(
                  color: AppColors.homeInk,
                  fontSize: 32,
                  height: 1.2,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.8,
                ),
              ),
              if (studyNote.summary.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  studyNote.summary,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 16,
                    height: 1.7,
                  ),
                ),
              ],
              const SizedBox(height: 34),
              if (blocks.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 56),
                  child: Text(
                    '이 노트에는 아직 본문이 없어요.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                )
              else
                for (final block in blocks)
                  _BlockRenderer(
                    block: block,
                    annotations: annotations,
                    disabled: actionDisabled,
                    onHighlight: () => _toggleHighlight(ref, block),
                    onAddMemo: () => _addMemo(context, ref, block.id),
                    onDeleteMemo: (memo) => ref
                        .read(annotationControllerProvider.notifier)
                        .deleteAnnotation(memo),
                  ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: actionDisabled
                    ? null
                    : () => _addMemo(context, ref, null),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.homeBrown,
                  side: const BorderSide(color: AppColors.border),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.edit_note, size: 20),
                label: const Text('내 필기 추가'),
              ),
              if (noteMemos.isNotEmpty) ...[
                const SizedBox(height: 18),
                for (final memo in noteMemos)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _MemoCard(
                      memo: memo,
                      onDelete: () => ref
                          .read(annotationControllerProvider.notifier)
                          .deleteAnnotation(memo),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _toggleHighlight(WidgetRef ref, NoteBlock block) {
    return ref
        .read(annotationControllerProvider.notifier)
        .toggleBlockHighlight(
          userId: userId,
          classId: classId,
          noteId: noteId,
          block: block,
          highlight: findBlockHighlight(annotations, block.id),
        );
  }

  Future<void> _addMemo(
    BuildContext context,
    WidgetRef ref,
    String? blockId,
  ) async {
    final content = await _showMemoDialog(context);
    if (content == null || content.trim().isEmpty) return;
    await ref.read(annotationControllerProvider.notifier).addMemo(
          userId: userId,
          classId: classId,
          noteId: noteId,
          blockId: blockId,
          content: content,
        );
  }
}

class _BlockRenderer extends StatelessWidget {
  const _BlockRenderer({
    required this.block,
    required this.annotations,
    required this.disabled,
    required this.onHighlight,
    required this.onAddMemo,
    required this.onDeleteMemo,
  });

  final NoteBlock block;
  final List<StudyAnnotation> annotations;
  final bool disabled;
  final VoidCallback onHighlight;
  final VoidCallback onAddMemo;
  final ValueChanged<StudyAnnotation> onDeleteMemo;

  @override
  Widget build(BuildContext context) {
    final highlight = findBlockHighlight(annotations, block.id);
    final memos = annotations
        .where(
          (annotation) =>
              annotation.type == AnnotationType.memo &&
              annotation.blockId == block.id,
        )
        .toList(growable: false);
    return Padding(
      padding: const EdgeInsets.only(bottom: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          switch (block.type) {
            NoteBlockType.heading => _HeadingBlock(block: block),
            NoteBlockType.code => _CodeBlock(block: block),
            NoteBlockType.quiz => const _QuickCheckBlock(),
            NoteBlockType.quote => _QuoteBlock(block: block),
            NoteBlockType.callout => _CalloutBlock(block: block),
            NoteBlockType.image => _ImageBlock(block: block),
            NoteBlockType.paragraph => _ParagraphBlock(
                block: block,
                highlighted: highlight != null,
              ),
          },
          if (block.type == NoteBlockType.paragraph) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _InlineAction(
                  icon: highlight == null
                      ? Icons.border_color_outlined
                      : Icons.format_color_reset,
                  label: highlight == null ? '문단 강조' : '강조 해제',
                  onPressed: disabled ? null : onHighlight,
                ),
                _InlineAction(
                  icon: Icons.chat_bubble_outline,
                  label: '메모',
                  onPressed: disabled ? null : onAddMemo,
                ),
              ],
            ),
          ],
          if (memos.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final memo in memos)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _MemoCard(
                  memo: memo,
                  onDelete: () => onDeleteMemo(memo),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _HeadingBlock extends StatelessWidget {
  const _HeadingBlock({required this.block});

  final NoteBlock block;

  @override
  Widget build(BuildContext context) => Text(
        block.content,
        style: const TextStyle(
          color: AppColors.homeInk,
          fontSize: 22,
          height: 1.35,
          fontWeight: FontWeight.w800,
        ),
      );
}

class _ParagraphBlock extends StatelessWidget {
  const _ParagraphBlock({required this.block, required this.highlighted});

  final NoteBlock block;
  final bool highlighted;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: highlighted
            ? const EdgeInsets.symmetric(horizontal: 10, vertical: 8)
            : EdgeInsets.zero,
        decoration: BoxDecoration(
          color: highlighted ? AppColors.noteHighlight : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: SelectableText(
          block.content,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 16,
            height: 1.85,
          ),
        ),
      );
}

class _CodeBlock extends StatelessWidget {
  const _CodeBlock({required this.block});

  final NoteBlock block;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.noteCode,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (block.language != null) ...[
              Text(
                block.language!,
                style: const TextStyle(
                  color: AppColors.textFaint,
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 10),
            ],
            SelectableText(
              block.content,
              style: const TextStyle(
                color: Colors.white,
                fontFamily: 'monospace',
                fontSize: 14,
                height: 1.6,
              ),
            ),
          ],
        ),
      );
}

class _QuoteBlock extends StatelessWidget {
  const _QuoteBlock({required this.block});

  final NoteBlock block;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(18, 14, 16, 14),
        decoration: const BoxDecoration(
          border: Border(left: BorderSide(color: AppColors.coral, width: 3)),
        ),
        child: Text(
          block.content,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 16,
            height: 1.7,
            fontStyle: FontStyle.italic,
          ),
        ),
      );
}

class _CalloutBlock extends StatelessWidget {
  const _CalloutBlock({required this.block});

  final NoteBlock block;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.noteMemo,
          border: Border.all(color: AppColors.homeDivider),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          block.content,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 15,
            height: 1.7,
          ),
        ),
      );
}

class _ImageBlock extends StatelessWidget {
  const _ImageBlock({required this.block});

  final NoteBlock block;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppColors.softGray,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            const Icon(Icons.image_outlined, color: AppColors.textFaint),
            const SizedBox(height: 8),
            Text(
              block.content,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ],
        ),
      );
}

class _QuickCheckBlock extends StatelessWidget {
  const _QuickCheckBlock();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.noteMemo,
          border: Border.all(color: AppColors.homeDivider),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.bolt, color: AppColors.coralDark, size: 18),
                SizedBox(width: 7),
                Text(
                  'Quick Check',
                  style: TextStyle(
                    color: AppColors.coralDark,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Spacer(),
                Text(
                  '준비 중',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
            SizedBox(height: 10),
            Text(
              '퀴즈 제출과 채점 기능은 다음 단계에서 연결됩니다.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ],
        ),
      );
}

class _InlineAction extends StatelessWidget {
  const _InlineAction({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => TextButton.icon(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: AppColors.textSecondary,
          backgroundColor: AppColors.softGray,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          visualDensity: VisualDensity.compact,
        ),
        icon: Icon(icon, size: 15),
        label: Text(label, style: const TextStyle(fontSize: 12)),
      );
}

class _MemoCard extends StatelessWidget {
  const _MemoCard({required this.memo, required this.onDelete});

  final StudyAnnotation memo;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        decoration: BoxDecoration(
          color: AppColors.noteMemo,
          border: Border.all(color: AppColors.homeDivider),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.chat_bubble_outline,
              size: 16,
              color: AppColors.coralDark,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                memo.content,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
            ),
            IconButton(
              tooltip: '메모 삭제',
              visualDensity: VisualDensity.compact,
              onPressed: onDelete,
              icon: const Icon(
                Icons.close,
                size: 16,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      );
}

Future<String?> _showMemoDialog(BuildContext context) async {
  final controller = TextEditingController();
  final result = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('내 필기 추가'),
      content: TextField(
        controller: controller,
        autofocus: true,
        maxLines: 4,
        decoration: const InputDecoration(
          hintText: '이 내용에 대한 생각이나 기억할 점을 적어보세요.',
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('취소'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, controller.text),
          child: const Text('저장'),
        ),
      ],
    ),
  );
  controller.dispose();
  return result;
}

void _showAnnotationSummary(
  BuildContext context,
  List<StudyAnnotation> annotations,
) {
  final highlights = annotations
      .where((annotation) => annotation.type == AnnotationType.highlight)
      .length;
  final memos = annotations
      .where((annotation) => annotation.type == AnnotationType.memo)
      .length;
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '내 학습 기록',
              style: TextStyle(
                color: AppColors.homeInk,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 16),
            Text('강조 $highlights개 · 메모 $memos개'),
          ],
        ),
      ),
    ),
  );
}

class _ReaderLoading extends StatelessWidget {
  const _ReaderLoading();

  @override
  Widget build(BuildContext context) => const Center(
        child: CircularProgressIndicator(color: AppColors.coral),
      );
}

class _ReaderError extends StatelessWidget {
  const _ReaderError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('노트를 불러오지 못했어요.'),
            const SizedBox(height: 8),
            TextButton(onPressed: onRetry, child: const Text('다시 시도')),
          ],
        ),
      );
}
