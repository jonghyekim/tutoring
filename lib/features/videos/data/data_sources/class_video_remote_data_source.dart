import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:tutoring/core/firebase/firebase_paths.dart';
import 'package:tutoring/features/videos/data/dtos/class_video_dto.dart';

class ClassVideoRemoteDataSource {
  ClassVideoRemoteDataSource(this._firestore);

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _videos(String classId) =>
      _firestore
          .collection(FirebasePaths.classes)
          .doc(classId)
          .collection(FirebasePaths.videos);

  Stream<List<ClassVideoDto>> watchClassVideos(String classId) =>
      _videos(classId)
          .orderBy('createdAt', descending: true)
          .snapshots()
          .map(
            (snapshot) => snapshot.docs
                .map(ClassVideoDto.fromFirestore)
                .toList(growable: false),
          );

  /// Writes the whole document; a DTO without an id gets a new one.
  Future<String> save(ClassVideoDto dto) async {
    final reference =
        dto.id.isEmpty
            ? _videos(dto.classId).doc()
            : _videos(dto.classId).doc(dto.id);
    await reference.set(dto.toFirestore());
    return reference.id;
  }

  Future<void> delete(String classId, String videoId) =>
      _videos(classId).doc(videoId).delete();
}
