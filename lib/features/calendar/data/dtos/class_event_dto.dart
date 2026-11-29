import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:tutoring/features/calendar/domain/entities/class_event.dart';

class ClassEventDto {
  const ClassEventDto({
    required this.id,
    required this.classId,
    required this.title,
    required this.memo,
    required this.startAt,
    required this.allDay,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String classId;
  final String title;
  final String memo;

  /// Null when the stored document has no usable start.
  final DateTime? startAt;
  final bool allDay;
  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory ClassEventDto.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data() ?? const <String, dynamic>{};
    final epoch = DateTime.fromMillisecondsSinceEpoch(0);
    return ClassEventDto(
      id: snapshot.id,
      classId: data['classId'] as String? ?? '',
      title: data['title'] as String? ?? '',
      memo: data['memo'] as String? ?? '',
      startAt: (data['startAt'] as Timestamp?)?.toDate(),
      allDay: data['allDay'] as bool? ?? true,
      createdBy: data['createdBy'] as String? ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? epoch,
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate() ?? epoch,
    );
  }

  factory ClassEventDto.fromDomain(ClassEvent event) => ClassEventDto(
    id: event.id,
    classId: event.classId,
    title: event.title,
    memo: event.memo,
    startAt: event.startAt,
    allDay: event.allDay,
    createdBy: event.createdBy,
    createdAt: event.createdAt,
    updatedAt: event.updatedAt,
  );

  Map<String, Object?> toFirestore() => {
    'classId': classId,
    'title': title,
    'memo': memo,
    'startAt': startAt == null ? null : Timestamp.fromDate(startAt!),
    'allDay': allDay,
    'createdBy': createdBy,
    'createdAt': Timestamp.fromDate(createdAt),
    'updatedAt': Timestamp.fromDate(updatedAt),
  };

  /// Null when the document cannot be placed on a day.
  ClassEvent? toDomain() {
    final start = startAt;
    if (start == null) return null;
    return ClassEvent(
      id: id,
      classId: classId,
      title: title,
      memo: memo,
      startAt: start,
      allDay: allDay,
      createdBy: createdBy,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}
