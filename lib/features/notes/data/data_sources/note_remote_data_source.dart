import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:tutoring/core/firebase/firebase_paths.dart';
import 'package:tutoring/features/notes/data/dtos/note_block_dto.dart';
import 'package:tutoring/features/notes/data/dtos/note_dto.dart';

class NoteRemoteDataSource {
  NoteRemoteDataSource(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _notes(String classId) =>
      _firestore
          .collection(FirebasePaths.classes)
          .doc(classId)
          .collection(FirebasePaths.notes);

  Stream<List<NoteDto>> watchPublishedNotes(String classId) {
    return _notes(classId)
        .where('status', isEqualTo: 'published')
        .orderBy('week', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(NoteDto.fromFirestore)
              .toList(growable: false),
        );
  }

  Future<NoteDto?> getNote(String classId, String noteId) async {
    final snapshot = await _notes(classId).doc(noteId).get();
    return snapshot.exists ? NoteDto.fromFirestore(snapshot) : null;
  }

  Stream<List<NoteBlockDto>> watchNoteBlocks(
    String classId,
    String noteId,
  ) {
    return _notes(classId)
        .doc(noteId)
        .collection(FirebasePaths.blocks)
        .orderBy('order')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(NoteBlockDto.fromFirestore)
              .toList(growable: false),
        );
  }
}
