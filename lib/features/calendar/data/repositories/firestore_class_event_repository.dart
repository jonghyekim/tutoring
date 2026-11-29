import 'package:tutoring/features/calendar/data/data_sources/class_event_remote_data_source.dart';
import 'package:tutoring/features/calendar/data/dtos/class_event_dto.dart';
import 'package:tutoring/features/calendar/domain/entities/class_event.dart';
import 'package:tutoring/features/calendar/domain/repositories/class_event_repository.dart';

class FirestoreClassEventRepository implements ClassEventRepository {
  const FirestoreClassEventRepository(this._remoteDataSource);

  final ClassEventRemoteDataSource _remoteDataSource;

  @override
  Stream<List<ClassEvent>> watchClassEvents(String classId) =>
      _remoteDataSource
          .watchClassEvents(classId)
          .map(
            (rows) => [
              for (final row in rows)
                if (row.toDomain() case final event?) event,
            ],
          );

  @override
  Future<String> saveEvent(ClassEvent event) =>
      _remoteDataSource.save(ClassEventDto.fromDomain(event));

  @override
  Future<void> deleteEvent({
    required String classId,
    required String eventId,
  }) => _remoteDataSource.delete(classId, eventId);
}
