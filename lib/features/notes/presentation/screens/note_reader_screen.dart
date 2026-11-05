import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/features/auth/presentation/controllers/auth_providers.dart';
import 'package:tutoring/features/classes/presentation/controllers/class_providers.dart';
import 'package:tutoring/features/notes/domain/entities/note_block.dart';
import 'package:tutoring/features/notes/domain/entities/study_annotation.dart';
import 'package:tutoring/features/notes/domain/entities/study_note.dart';
import 'package:tutoring/features/notes/presentation/controllers/note_annotation_session_controller.dart';
import 'package:tutoring/features/notes/presentation/controllers/note_providers.dart';
import 'package:tutoring/features/notes/presentation/services/note_pdf_export_service.dart';
import 'package:tutoring/features/notes/presentation/widgets/block_annotation_surface.dart';
import 'package:tutoring/features/quizzes/presentation/widgets/quick_check_solver.dart';

class NoteReaderScreen extends ConsumerWidget {
  const NoteReaderScreen({
    super.key,
    required this.classId,
    required this.noteId,
    this.targetBlockId,
  });

  final String classId;
  final String noteId;
  final String? targetBlockId;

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
    final sessionKey = (
      userId: user.uid,
      classId: classId,
      noteId: noteId,
    );
    final session = ref.watch(noteAnnotationSessionProvider(sessionKey));
    final remoteAnnotations =
        annotations.asData?.value ?? const <StudyAnnotation>[];
    final annotationItems = session.merge(remoteAnnotations);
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
            onSelected: (value) async {
              if (value == 'annotations') {
                _showAnnotationSummary(context, annotationItems);
              } else if (value == 'visibility') {
                ref
                    .read(noteAnnotationSessionProvider(sessionKey).notifier)
                    .toggleVisibility();
              } else if (value == 'pdf-personal' || value == 'pdf-tutor') {
                final studyNote = note.asData?.value;
                final noteBlocks = blocks.asData?.value;
                if (studyNote == null || noteBlocks == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('노트를 모두 불러온 뒤 다시 시도해주세요.')),
                  );
                  return;
                }
                try {
                  await const NotePdfExportService().export(
                    note: studyNote,
                    classTitle: studyClass?.title ?? 'StudyTogether',
                    blocks: noteBlocks,
                    annotations: annotationItems,
                    includePersonalAnnotations: value == 'pdf-personal',
                  );
                } catch (_) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('PDF를 만들지 못했어요. 다시 시도해주세요.')),
                    );
                  }
                }
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'annotations',
                child: Text('내 학습 기록 보기'),
              ),
              PopupMenuItem(
                value: 'visibility',
                child: Text(session.annotationsVisible ? '내 필기 숨기기' : '내 필기 보이기'),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'pdf-personal',
                child: Text('PDF · 튜터 노트 + 내 필기'),
              ),
              const PopupMenuItem(
                value: 'pdf-tutor',
                child: Text('PDF · 튜터 노트만'),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          _ReaderModeBar(sessionKey: sessionKey, state: session),
          if (session.mode == NoteReaderMode.annotate)
            _AnnotationToolbar(sessionKey: sessionKey, state: session),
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
                    sessionKey: sessionKey,
                    session: session,
                    targetBlockId: targetBlockId,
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

class _ReaderModeBar extends ConsumerWidget {
  const _ReaderModeBar({required this.sessionKey, required this.state});

  final AnnotationSessionKey sessionKey;
  final NoteAnnotationSessionState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Container(
        color: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Center(
          child: SegmentedButton<NoteReaderMode>(
            segments: const [
              ButtonSegment(
                value: NoteReaderMode.read,
                icon: Icon(Icons.menu_book_outlined, size: 17),
                label: Text('읽기'),
              ),
              ButtonSegment(
                value: NoteReaderMode.annotate,
                icon: Icon(Icons.draw_outlined, size: 17),
                label: Text('필기'),
              ),
            ],
            selected: <NoteReaderMode>{state.mode},
            showSelectedIcon: false,
            onSelectionChanged: (selected) => ref
                .read(noteAnnotationSessionProvider(sessionKey).notifier)
                .setMode(selected.first),
          ),
        ),
      );
}

class _AnnotationToolbar extends ConsumerWidget {
  const _AnnotationToolbar({required this.sessionKey, required this.state});

  final AnnotationSessionKey sessionKey;
  final NoteAnnotationSessionState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller =
        ref.read(noteAnnotationSessionProvider(sessionKey).notifier);
    return Material(
      color: AppColors.softGray,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            _ToolButton(
              icon: Icons.edit_outlined,
              label: '펜',
              selected: state.tool == AnnotationTool.pen,
              onPressed: () => controller.setTool(AnnotationTool.pen),
            ),
            _ToolButton(
              icon: Icons.brush_outlined,
              label: '형광펜',
              selected: state.tool == AnnotationTool.highlighter,
              onPressed: () => controller.setTool(AnnotationTool.highlighter),
            ),
            _ToolButton(
              icon: Icons.text_fields,
              label: '텍스트',
              selected: state.tool == AnnotationTool.text,
              onPressed: () => controller.setTool(AnnotationTool.text),
            ),
            _ToolButton(
              icon: Icons.auto_fix_normal_outlined,
              label: '지우개',
              selected: state.tool == AnnotationTool.eraser,
              onPressed: () => controller.setTool(AnnotationTool.eraser),
            ),
            PopupMenuButton<double>(
              tooltip: '선 굵기',
              onSelected: controller.setStrokeWidth,
              icon: const Icon(Icons.line_weight),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 1.6, child: Text('얇게')),
                PopupMenuItem(value: 2.6, child: Text('보통')),
                PopupMenuItem(value: 4.2, child: Text('굵게')),
              ],
            ),
            for (final color in const <int>[
              0xFF5D4E49,
              0xFFEE8A68,
              0xFF6F8B65,
              0xFFF2C94C,
            ])
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => controller.setColor(color),
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: Color(color),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: state.colorValue == color
                            ? AppColors.homeInk
                            : Colors.white,
                        width: 2,
                      ),
                    ),
                  ),
                ),
              ),
            const SizedBox(width: 8),
            const SizedBox(height: 26, child: VerticalDivider()),
            IconButton(
              tooltip: '실행 취소',
              onPressed: state.canUndo ? controller.undo : null,
              icon: const Icon(Icons.undo),
            ),
            IconButton(
              tooltip: '다시 실행',
              onPressed: state.canRedo ? controller.redo : null,
              icon: const Icon(Icons.redo),
            ),
            IconButton(
              tooltip: state.annotationsVisible ? '필기 숨기기' : '필기 보이기',
              onPressed: controller.toggleVisibility,
              icon: Icon(
                state.annotationsVisible
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
            if (state.isSaving) ...[
              const SizedBox(width: 8),
              const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 6),
              const Text('저장 중', style: TextStyle(fontSize: 11)),
            ],
          ],
        ),
      ),
    );
  }
}

class _ToolButton extends StatelessWidget {
  const _ToolButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: TextButton.icon(
          onPressed: onPressed,
          style: TextButton.styleFrom(
            foregroundColor:
                selected ? AppColors.coralDark : AppColors.textSecondary,
            backgroundColor: selected ? AppColors.coralSoft : Colors.white,
          ),
          icon: Icon(icon, size: 17),
          label: Text(label),
        ),
      );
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
    required this.sessionKey,
    required this.session,
    required this.targetBlockId,
  });

  final StudyNote studyNote;
  final String classTitle;
  final List<NoteBlock> blocks;
  final List<StudyAnnotation> annotations;
  final String userId;
  final String classId;
  final String noteId;
  final bool actionDisabled;
  final AnnotationSessionKey sessionKey;
  final NoteAnnotationSessionState session;
  final String? targetBlockId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final displayedAnnotations = session.annotationsVisible
        ? annotations
        : annotations
            .where((annotation) => annotation.type == AnnotationType.bookmark)
            .toList(growable: false);
    final noteMemos = displayedAnnotations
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
                  _buildBlock(context, ref, block, displayedAnnotations),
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

  Widget _buildBlock(
    BuildContext context,
    WidgetRef ref,
    NoteBlock block,
    List<StudyAnnotation> displayedAnnotations,
  ) {
    final rendered = _BlockRenderer(
      block: block,
      classId: classId,
      noteId: noteId,
      annotations: displayedAnnotations,
      disabled: actionDisabled,
      onHighlight: () => _toggleHighlight(ref, block),
      onAddMemo: () => _addMemo(context, ref, block.id),
      onDeleteMemo: (memo) => ref
          .read(annotationControllerProvider.notifier)
          .deleteAnnotation(memo),
      sessionKey: sessionKey,
      readerMode: session.mode,
      annotationTool: session.tool,
      annotationsVisible: session.annotationsVisible,
    );
    if (targetBlockId == null || block.id != targetBlockId) return rendered;
    return _RelatedBlockTarget(
      key: ValueKey('related-$targetBlockId'),
      child: rendered,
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

class _RelatedBlockTarget extends StatefulWidget {
  const _RelatedBlockTarget({super.key, required this.child});

  final Widget child;

  @override
  State<_RelatedBlockTarget> createState() => _RelatedBlockTargetState();
}

class _RelatedBlockTargetState extends State<_RelatedBlockTarget> {
  Timer? _highlightTimer;
  var _highlighted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
  }

  Future<void> _reveal() async {
    if (!mounted) return;
    setState(() => _highlighted = true);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await Scrollable.ensureVisible(
        context,
        duration: const Duration(milliseconds: 480),
        curve: Curves.easeOutCubic,
        alignment: .16,
      );
      if (!mounted) return;
      _highlightTimer?.cancel();
      _highlightTimer = Timer(const Duration(milliseconds: 1600), () {
        if (mounted) setState(() => _highlighted = false);
      });
    });
  }

  @override
  void dispose() {
    _highlightTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOut,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: _highlighted ? AppColors.coralSoft : Colors.transparent,
          border: Border.all(
            color: _highlighted ? AppColors.coral : Colors.transparent,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: widget.child,
      );
}

class _BlockRenderer extends ConsumerWidget {
  const _BlockRenderer({
    required this.block,
    required this.classId,
    required this.noteId,
    required this.annotations,
    required this.disabled,
    required this.onHighlight,
    required this.onAddMemo,
    required this.onDeleteMemo,
    required this.sessionKey,
    required this.readerMode,
    required this.annotationTool,
    required this.annotationsVisible,
  });

  final NoteBlock block;
  final String classId;
  final String noteId;
  final List<StudyAnnotation> annotations;
  final bool disabled;
  final VoidCallback onHighlight;
  final VoidCallback onAddMemo;
  final ValueChanged<StudyAnnotation> onDeleteMemo;
  final AnnotationSessionKey sessionKey;
  final NoteReaderMode readerMode;
  final AnnotationTool annotationTool;
  final bool annotationsVisible;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final highlight = findBlockHighlight(annotations, block.id);
    final memos = annotations
        .where(
          (annotation) =>
              annotation.type == AnnotationType.memo &&
              annotation.blockId == block.id,
        )
        .toList(growable: false);
    final sessionController =
        ref.read(noteAnnotationSessionProvider(sessionKey).notifier);
    final content = switch (block.type) {
      NoteBlockType.heading => _HeadingBlock(block: block, level: 1),
      NoteBlockType.heading2 => _HeadingBlock(block: block, level: 2),
      NoteBlockType.heading3 => _HeadingBlock(block: block, level: 3),
      NoteBlockType.code => _CodeBlock(block: block),
      NoteBlockType.quiz => _QuickCheckBlock(
          classId: classId,
          noteId: noteId,
          block: block,
        ),
      NoteBlockType.quote => _QuoteBlock(block: block),
      NoteBlockType.callout => _CalloutBlock(block: block),
      NoteBlockType.image => _ImageBlock(block: block),
      NoteBlockType.paragraph => _ParagraphBlock(
          block: block,
          highlighted: highlight != null,
        ),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BlockAnnotationSurface(
            blockId: block.id,
            annotations: annotations,
            mode: readerMode,
            tool: annotationTool,
            visible: annotationsVisible,
            strokeWidth: ref
                .watch(noteAnnotationSessionProvider(sessionKey))
                .strokeWidth,
            colorValue: ref
                .watch(noteAnnotationSessionProvider(sessionKey))
                .colorValue,
            onAddStroke: (stroke, type) => sessionController.addStroke(
              blockId: block.id,
              stroke: stroke,
              type: type,
            ),
            onAddText: (content, x, y) => sessionController.addText(
              blockId: block.id,
              content: content,
              x: x,
              y: y,
            ),
            onUpdateText: sessionController.updateText,
            onDelete: sessionController.delete,
            child: content,
          ),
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
  const _HeadingBlock({required this.block, required this.level});

  final NoteBlock block;
  final int level;

  @override
  Widget build(BuildContext context) => Text(
        block.content,
        style: TextStyle(
          color: AppColors.homeInk,
          fontSize: level == 1 ? 26 : level == 2 ? 22 : 18,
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
  const _QuickCheckBlock({
    required this.classId,
    required this.noteId,
    required this.block,
  });

  final String classId;
  final String noteId;
  final NoteBlock block;

  @override
  Widget build(BuildContext context) {
    final hasReference = block.quizId != null && block.questionId != null;
    return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.noteMemo,
          border: Border.all(color: AppColors.homeDivider),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.bolt, color: AppColors.coralDark, size: 18),
                const SizedBox(width: 7),
                const Text(
                  'Quick Check',
                  style: TextStyle(
                    color: AppColors.coralDark,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                Text(
                  hasReference ? '실전 문제' : '연결 없음',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (!hasReference)
              const Text(
                'Quick Check 참조가 없어요.',
                style: TextStyle(color: AppColors.textSecondary),
              )
            else
              QuickCheckSolver(
                classId: classId,
                quizId: block.quizId!,
                questionId: block.questionId!,
                noteId: noteId,
              ),
          ],
        ),
      );
  }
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
  final drawings = annotations
      .where(
        (annotation) => annotation.type == AnnotationType.drawing ||
            annotation.type == AnnotationType.freehandHighlight,
      )
      .length;
  final texts = annotations
      .where((annotation) => annotation.type == AnnotationType.text)
      .length;
  final bookmarks = annotations
      .where((annotation) => annotation.type == AnnotationType.bookmark)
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
            Text(
              '문단 강조 $highlights개 · 메모 $memos개 · '
              '자유 필기 $drawings개 · 텍스트 $texts개 · 북마크 $bookmarks개',
            ),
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
