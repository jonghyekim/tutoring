import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:tutoring/features/notes/domain/entities/study_annotation.dart';

class AnnotationDto {
  const AnnotationDto({
    required this.id,
    required this.userId,
    required this.classId,
    required this.noteId,
    required this.blockId,
    required this.type,
    required this.content,
    required this.selectedText,
    required this.startOffset,
    required this.endOffset,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String userId;
  final String classId;
  final String noteId;
  final String? blockId;
  final String type;
  final String content;
  final String? selectedText;
  final int? startOffset;
  final int? endOffset;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory AnnotationDto.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) => AnnotationDto.fromMap(
    snapshot.id,
    snapshot.data() ?? const <String, dynamic>{},
  );

  factory AnnotationDto.fromMap(String id, Map<String, dynamic> data) {
    final createdAt = (data['createdAt'] as Timestamp?)?.toDate();
    final updatedAt = (data['updatedAt'] as Timestamp?)?.toDate();
    return AnnotationDto(
      id: id,
      userId: data['userId'] as String? ?? '',
      classId: data['classId'] as String? ?? '',
      noteId: data['noteId'] as String? ?? '',
      blockId: data['blockId'] as String?,
      type: data['type'] as String? ?? 'highlight',
      content: data['content'] as String? ?? '',
      selectedText: data['selectedText'] as String?,
      startOffset: (data['startOffset'] as num?)?.toInt(),
      endOffset: (data['endOffset'] as num?)?.toInt(),
      createdAt: createdAt ?? DateTime.fromMillisecondsSinceEpoch(0),
      updatedAt: updatedAt ?? createdAt ?? DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  Map<String, Object?> toFirestore() => {
    'userId': userId,
    'classId': classId,
    'noteId': noteId,
    'blockId': blockId,
    'type': type,
    'content': content,
    'selectedText': selectedText,
    'startOffset': startOffset,
    'endOffset': endOffset,
    'createdAt': Timestamp.fromDate(createdAt),
    'updatedAt': Timestamp.fromDate(updatedAt),
  };

  factory AnnotationDto.fromDomain(StudyAnnotation annotation) => AnnotationDto(
    id: annotation.id,
    userId: annotation.userId,
    classId: annotation.classId,
    noteId: annotation.noteId,
    blockId: annotation.blockId,
    type: annotation.type.firestoreValue,
    content: annotation.content,
    selectedText: annotation.selectedText,
    startOffset: annotation.startOffset,
    endOffset: annotation.endOffset,
    createdAt: annotation.createdAt,
    updatedAt: annotation.updatedAt,
  );

  StudyAnnotation toDomain() => StudyAnnotation(
    id: id,
    userId: userId,
    classId: classId,
    noteId: noteId,
    blockId: blockId,
    type: AnnotationType.fromFirestore(type),
    content: content,
    selectedText: selectedText,
    startOffset: startOffset,
    endOffset: endOffset,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );
}
