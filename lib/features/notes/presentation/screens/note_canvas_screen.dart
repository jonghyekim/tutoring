import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/features/notes/presentation/controllers/note_providers.dart';
import 'package:tutoring/features/notes/presentation/widgets/excalidraw_canvas.dart';

/// Full-bleed Excalidraw workspace replacing the old block drawing mode.
class NoteCanvasScreen extends ConsumerWidget {
  const NoteCanvasScreen({
    super.key,
    required this.classId,
    required this.noteId,
  });

  final String classId;
  final String noteId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (classId: classId, noteId: noteId);
    final note = ref.watch(noteProvider(key));
    final blocks = ref.watch(noteBlocksProvider(key));

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        leading: IconButton(
          tooltip: '노트로 돌아가기',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text('노트 위에 자유 필기'),
      ),
      body: note.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const _LoadError(),
        data: (studyNote) {
          if (studyNote == null) return const _LoadError();
          return blocks.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => const _LoadError(),
            data: (items) => ExcalidrawCanvas(
              canvasId: '$classId-$noteId',
              noteJson: jsonEncode({
                'title': studyNote.title,
                'summary': studyNote.summary,
                'week': studyNote.week,
                'blocks': [
                  for (final block in items)
                    {
                      'type': block.type.firestoreValue,
                      'content': block.content,
                      'language': block.language,
                    },
                ],
              }),
            ),
          );
        },
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError();

  @override
  Widget build(BuildContext context) => const Center(
    child: Text('노트를 불러오지 못했어요. 이전 화면에서 다시 열어주세요.'),
  );
}
