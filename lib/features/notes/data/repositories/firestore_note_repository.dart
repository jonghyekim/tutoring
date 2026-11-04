import 'package:tutoring/features/notes/data/data_sources/note_remote_data_source.dart';
import 'package:tutoring/features/notes/domain/entities/note_block.dart';
import 'package:tutoring/features/notes/domain/entities/note_status.dart';
import 'package:tutoring/features/notes/domain/entities/study_note.dart';
import 'package:tutoring/features/notes/domain/repositories/note_repository.dart';

class FirestoreNoteRepository implements NoteRepository {
  const FirestoreNoteRepository(this._remoteDataSource);

  final NoteRemoteDataSource _remoteDataSource;

  @override
  Stream<List<StudyNote>> watchPublishedNotes(String classId) =>
      _remoteDataSource.watchPublishedNotes(classId).map(
            (items) => items
                .map((item) => item.toDomain())
                .where((note) => note.status == NoteStatus.published)
                .toList(growable: false),
          );

  @override
  Future<StudyNote?> getNote(String classId, String noteId) async {
    final dto = await _remoteDataSource.getNote(classId, noteId);
    final note = dto?.toDomain();
    return note?.status == NoteStatus.published ? note : null;
  }

  @override
  Stream<List<NoteBlock>> watchNoteBlocks(String classId, String noteId) =>
      _remoteDataSource.watchNoteBlocks(classId, noteId).map(
            (items) => items
                .map((item) => item.toDomain())
                .toList(growable: false),
          );
}
