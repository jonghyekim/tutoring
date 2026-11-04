import 'package:tutoring/features/classes/domain/entities/study_class.dart';

abstract interface class ClassRepository {
  Stream<List<StudyClass>> watchMyClasses(String userId);
  Stream<StudyClass?> watchClass(String classId);

  Future<StudyClass> createClass({
    required String userId,
    required String tutorName,
    required String title,
    required String description,
  });

  Future<StudyClass> joinClass({
    required String userId,
    required String inviteCode,
  });
}
