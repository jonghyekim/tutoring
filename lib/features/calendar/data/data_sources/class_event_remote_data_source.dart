import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:tutoring/core/firebase/firebase_paths.dart';
import 'package:tutoring/features/calendar/data/dtos/class_event_dto.dart';

class ClassEventRemoteDataSource {
  ClassEventRemoteDataSource(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _events(String classId) =>
      _firestore
          .collection(FirebasePaths.classes)
          .doc(classId)
          .collection(FirebasePaths.events);

  Stream<List<ClassEventDto>> watchClassEvents(String classId) =>
      _events(classId)
          .orderBy('startAt')
          .snapshots()
          .map(
            (snapshot) => snapshot.docs
                .map(ClassEventDto.fromFirestore)
                .toList(growable: false),
          );

  /// Writes the whole document; a DTO without an id gets a new one.
  Future<String> save(ClassEventDto dto) async {
    final reference =
        dto.id.isEmpty ? _events(dto.classId).doc() : _events(dto.classId).doc(dto.id);
    await reference.set(dto.toFirestore());
    return reference.id;
  }

  Future<void> delete(String classId, String eventId) =>
      _events(classId).doc(eventId).delete();
}
