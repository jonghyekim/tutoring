import 'package:tutoring/features/notes/domain/entities/note_status.dart';

class StudyNote {
  const StudyNote({
    required this.id,
    required this.classId,
    required this.title,
    required this.summary,
    required this.week,
    required this.authorId,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
    required this.publishedAt,
  });

  final String id;
  final String classId;
  final String title;
  final String summary;
  final int week;
  final String authorId;
  final NoteStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? publishedAt;

  String get weekLabel => 'W${week.toString().padLeft(2, '0')}';
}

List<StudyNote> publishedNotes(Iterable<StudyNote> notes) => notes
    .where((note) => note.status == NoteStatus.published)
    .toList(growable: false);
