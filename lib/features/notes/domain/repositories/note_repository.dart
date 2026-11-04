import 'package:tutoring/features/notes/domain/entities/note_block.dart';
import 'package:tutoring/features/notes/domain/entities/study_note.dart';

abstract interface class NoteRepository {
  Stream<List<StudyNote>> watchPublishedNotes(String classId);

  Future<StudyNote?> getNote(String classId, String noteId);

  Stream<List<NoteBlock>> watchNoteBlocks(String classId, String noteId);
}
