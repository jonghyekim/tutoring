import 'package:tutoring/features/classes/domain/entities/class_member.dart';
import 'package:tutoring/features/classes/domain/entities/study_class.dart';

abstract interface class ClassRepository {
  Stream<List<StudyClass>> watchMyClasses(String userId);
  Stream<StudyClass?> watchClass(String classId);

  /// Tutor and students of a class, oldest member first.
  Stream<List<ClassMember>> watchMembers(String classId);

  Future<StudyClass> createClass({
    required String userId,
    required String tutorName,
    required String title,
    required String description,
  });

  Future<StudyClass> joinClass({
    required String userId,
    required String userName,
    required String inviteCode,
  });
}
