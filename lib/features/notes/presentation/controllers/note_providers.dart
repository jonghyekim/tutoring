import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tutoring/features/notes/data/note_data_providers.dart';
import 'package:tutoring/features/notes/domain/entities/note_block.dart';
import 'package:tutoring/features/notes/domain/entities/study_annotation.dart';
import 'package:tutoring/features/notes/domain/entities/study_note.dart';

export 'package:tutoring/features/notes/data/note_data_providers.dart'
    show annotationRepositoryProvider, noteRepositoryProvider;

typedef NoteKey = ({String classId, String noteId});
typedef AnnotationKey = ({String userId, String noteId});

final publishedNotesProvider =
    StreamProvider.family<List<StudyNote>, String>((ref, classId) {
  return ref.watch(noteRepositoryProvider).watchPublishedNotes(classId);
});

final noteProvider = FutureProvider.family<StudyNote?, NoteKey>((ref, key) {
  return ref.watch(noteRepositoryProvider).getNote(key.classId, key.noteId);
});

final noteBlocksProvider =
    StreamProvider.family<List<NoteBlock>, NoteKey>((ref, key) {
  return ref
      .watch(noteRepositoryProvider)
      .watchNoteBlocks(key.classId, key.noteId);
});

final annotationsProvider =
    StreamProvider.family<List<StudyAnnotation>, AnnotationKey>((ref, key) {
  return ref.watch(annotationRepositoryProvider).watchAnnotations(
        userId: key.userId,
        noteId: key.noteId,
      );
});

final annotationControllerProvider =
    AsyncNotifierProvider<AnnotationController, void>(AnnotationController.new);

class AnnotationController extends AsyncNotifier<void> {
  @override
  Future<void> build() async {}

  Future<bool> addMemo({
    required String userId,
    required String classId,
    required String noteId,
    required String? blockId,
    required String content,
  }) => _run(() => ref.read(annotationRepositoryProvider).createAnnotation(
        userId: userId,
        classId: classId,
        noteId: noteId,
        blockId: blockId,
        type: AnnotationType.memo,
        content: content.trim(),
      ));

  Future<bool> toggleBookmark({
    required String userId,
    required String classId,
    required String noteId,
    required StudyAnnotation? bookmark,
  }) => _run(() async {
        final repository = ref.read(annotationRepositoryProvider);
        if (bookmark != null) {
          await repository.deleteAnnotation(
            userId: userId,
            annotationId: bookmark.id,
          );
        } else {
          await repository.createAnnotation(
            userId: userId,
            classId: classId,
            noteId: noteId,
            blockId: null,
            type: AnnotationType.bookmark,
            content: '',
          );
        }
      });

  Future<bool> toggleBlockHighlight({
    required String userId,
    required String classId,
    required String noteId,
    required NoteBlock block,
    required StudyAnnotation? highlight,
  }) => _run(() async {
        final repository = ref.read(annotationRepositoryProvider);
        if (highlight != null) {
          await repository.deleteAnnotation(
            userId: userId,
            annotationId: highlight.id,
          );
        } else {
          await repository.createAnnotation(
            userId: userId,
            classId: classId,
            noteId: noteId,
            blockId: block.id,
            type: AnnotationType.highlight,
            content: '',
            selectedText: block.content,
            startOffset: 0,
            endOffset: block.content.length,
          );
        }
      });

  Future<bool> deleteAnnotation(StudyAnnotation annotation) => _run(
        () => ref.read(annotationRepositoryProvider).deleteAnnotation(
              userId: annotation.userId,
              annotationId: annotation.id,
            ),
      );

  Future<bool> _run(Future<Object?> Function() action) async {
    if (state.isLoading) return false;
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      await action();
    });
    return !state.hasError;
  }
}
