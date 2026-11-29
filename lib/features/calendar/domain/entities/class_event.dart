/// Something the tutor put on the class calendar (a study session, an exam
/// day). Stored under `classes/{classId}/events`; every member can read it.
class ClassEvent {
  const ClassEvent({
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

  /// Limits of the input fields. The security rules allow more, so a title
  /// with wide characters is never rejected by the server.
  static const maxTitleLength = 60;
  static const maxMemoLength = 500;

  /// Why [title] cannot be saved, or null when it can.
  static String? titleError(String title) =>
      title.trim().isEmpty ? '일정 제목을 입력해주세요.' : null;

  /// Empty for an event that has not been saved yet.
  final String id;
  final String classId;
  final String title;
  final String memo;

  /// When it starts. For an [allDay] event this is local midnight of the day
  /// and the time part carries no meaning.
  final DateTime startAt;
  final bool allDay;
  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  ClassEvent copyWith({
    String? id,
    String? title,
    String? memo,
    DateTime? startAt,
    bool? allDay,
    DateTime? updatedAt,
  }) => ClassEvent(
    id: id ?? this.id,
    classId: classId,
    title: title ?? this.title,
    memo: memo ?? this.memo,
    startAt: startAt ?? this.startAt,
    allDay: allDay ?? this.allDay,
    createdBy: createdBy,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}
