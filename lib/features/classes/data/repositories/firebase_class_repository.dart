import 'package:tutoring/features/classes/data/data_sources/class_remote_data_source.dart';
import 'package:tutoring/features/classes/domain/entities/study_class.dart';
import 'package:tutoring/features/classes/domain/repositories/class_repository.dart';

class FirebaseClassRepository implements ClassRepository {
  const FirebaseClassRepository(this._remoteDataSource);

  final ClassRemoteDataSource _remoteDataSource;

  @override
  Stream<List<StudyClass>> watchMyClasses(String userId) => _remoteDataSource
      .watchMyClasses(userId)
      .map(
        (items) => items
            .map((item) => item.toDomain())
            .toList(growable: false),
      );

  @override
  Stream<StudyClass?> watchClass(String classId) => _remoteDataSource
      .watchClass(classId)
      .map((item) => item?.toDomain());

  @override
  Future<StudyClass> createClass({
    required String userId,
    required String tutorName,
    required String title,
    required String description,
  }) async => (await _remoteDataSource.createClass(
    userId: userId,
    tutorName: tutorName,
    title: title,
    description: description,
  )).toDomain();

  @override
  Future<StudyClass> joinClass({
    required String userId,
    required String inviteCode,
  }) async => (await _remoteDataSource.joinClass(
    userId: userId,
    inviteCode: inviteCode,
  )).toDomain();
}
