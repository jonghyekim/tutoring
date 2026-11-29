import 'package:tutoring/features/calendar/domain/entities/class_event.dart';

abstract interface class ClassEventRepository {
  /// Events of one class, earliest first.
  Stream<List<ClassEvent>> watchClassEvents(String classId);

  /// Creates [event] when its id is empty, otherwise overwrites the stored
  /// one. Returns the id.
  Future<String> saveEvent(ClassEvent event);

  Future<void> deleteEvent({required String classId, required String eventId});
}
