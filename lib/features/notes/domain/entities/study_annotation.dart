enum AnnotationType {
  highlight('highlight'),
  memo('memo'),
  bookmark('bookmark');

  const AnnotationType(this.firestoreValue);

  final String firestoreValue;

  static AnnotationType fromFirestore(String? value) => switch (value) {
    'memo' => AnnotationType.memo,
    'bookmark' => AnnotationType.bookmark,
    _ => AnnotationType.highlight,
  };
}

class StudyAnnotation {
  const StudyAnnotation({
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
  final AnnotationType type;
  final String content;
  final String? selectedText;
  final int? startOffset;
  final int? endOffset;
  final DateTime createdAt;
  final DateTime updatedAt;
}

StudyAnnotation? findBookmark(Iterable<StudyAnnotation> annotations) {
  for (final annotation in annotations) {
    if (annotation.type == AnnotationType.bookmark) return annotation;
  }
  return null;
}

StudyAnnotation? findBlockHighlight(
  Iterable<StudyAnnotation> annotations,
  String blockId,
) {
  for (final annotation in annotations) {
    if (annotation.type == AnnotationType.highlight &&
        annotation.blockId == blockId) {
      return annotation;
    }
  }
  return null;
}
