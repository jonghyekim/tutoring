import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:tutoring/core/firebase/firebase_paths.dart';
import 'package:tutoring/features/classes/data/dtos/class_member_dto.dart';
import 'package:tutoring/features/classes/data/dtos/study_class_dto.dart';

class ClassRemoteDataSource {
  ClassRemoteDataSource(this._firestore);

  final FirebaseFirestore _firestore;
  final Random _random = Random.secure();

  CollectionReference<Map<String, dynamic>> get _classes =>
      _firestore.collection(FirebasePaths.classes);

  CollectionReference<Map<String, dynamic>> _memberships(String uid) =>
      _firestore
          .collection(FirebasePaths.users)
          .doc(uid)
          .collection(FirebasePaths.classMemberships);

  Stream<List<StudyClassDto>> watchMyClasses(String uid) {
    return _memberships(uid)
        .orderBy('joinedAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(StudyClassDto.fromFirestore)
              .toList(growable: false),
        );
  }

  Stream<List<ClassMemberDto>> watchMembers(String classId) => _classes
      .doc(classId)
      .collection(FirebasePaths.members)
      .orderBy('joinedAt')
      .snapshots()
      .map(
        (snapshot) => snapshot.docs
            .map(ClassMemberDto.fromFirestore)
            .toList(growable: false),
      );

  Stream<StudyClassDto?> watchClass(String classId) {
    return _classes.doc(classId).snapshots().map(
      (snapshot) => snapshot.exists
          ? StudyClassDto.fromFirestore(snapshot)
          : null,
    );
  }

  Future<StudyClassDto> createClass({
    required String userId,
    required String tutorName,
    required String title,
    required String description,
  }) async {
    final reference = _classes.doc();
    final dto = StudyClassDto(
      id: reference.id,
      title: title.trim(),
      category: 'STUDY',
      description: description.trim(),
      tutorId: userId,
      tutorName: tutorName.trim().isEmpty ? 'Tutor' : tutorName.trim(),
      inviteCode: _inviteCode(),
      recentTopic: '첫 학습을 시작해 보세요',
      progress: 0,
      memberCount: 1,
      noteCount: 0,
      createdAt: DateTime.now(),
    );
    final batch = _firestore.batch();
    batch.set(reference, dto.toFirestore());
    batch.set(reference.collection(FirebasePaths.members).doc(userId), {
      'uid': userId,
      'role': 'tutor',
      'name': dto.tutorName,
      'joinedAt': FieldValue.serverTimestamp(),
    });
    batch.set(
      _memberships(userId).doc(reference.id),
      dto.toMembershipFirestore('tutor'),
    );
    await batch.commit();
    return dto;
  }

  Future<StudyClassDto> joinClass({
    required String userId,
    required String userName,
    required String inviteCode,
  }) async {
    final normalized = inviteCode.trim().toUpperCase();
    final result = await _classes
        .where('inviteCode', isEqualTo: normalized)
        .limit(1)
        .get();
    if (result.docs.isEmpty) throw StateError('invite-code-not-found');

    final classReference = result.docs.single.reference;
    final memberReference =
        classReference.collection(FirebasePaths.members).doc(userId);
    final membershipReference = _memberships(userId).doc(classReference.id);

    return _firestore.runTransaction((transaction) async {
      final classSnapshot = await transaction.get(classReference);
      final membershipSnapshot = await transaction.get(membershipReference);
      final dto = StudyClassDto.fromFirestore(classSnapshot);
      if (membershipSnapshot.exists) return dto;

      transaction.set(memberReference, {
        'uid': userId,
        'role': 'tutee',
        'name': userName.trim(),
        'joinedAt': FieldValue.serverTimestamp(),
      });
      transaction.set(
        membershipReference,
        {
          ...dto.toMembershipFirestore('tutee'),
          'memberCount': dto.memberCount + 1,
        },
      );
      transaction.update(classReference, {
        'memberCount': FieldValue.increment(1),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return dto;
    });
  }

  String _inviteCode() {
    const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final suffix = List.generate(
      6,
      (_) => alphabet[_random.nextInt(alphabet.length)],
    ).join();
    return 'STUDY-$suffix';
  }
}
