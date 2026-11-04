import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:tutoring/features/notes/domain/entities/note_block.dart';

class NoteBlockDto {
  const NoteBlockDto({
    required this.id,
    required this.noteId,
    required this.type,
    required this.order,
    required this.content,
    required this.language,
  });

  final String id;
  final String noteId;
  final String type;
  final int order;
  final String content;
  final String? language;

  factory NoteBlockDto.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) => NoteBlockDto.fromMap(
    snapshot.id,
    snapshot.data() ?? const <String, dynamic>{},
  );

  factory NoteBlockDto.fromMap(String id, Map<String, dynamic> data) {
    return NoteBlockDto(
      id: id,
      noteId: data['noteId'] as String? ?? '',
      type: data['type'] as String? ?? 'paragraph',
      order: (data['order'] as num?)?.toInt() ?? 0,
      content: data['content'] as String? ?? '',
      language: data['language'] as String?,
    );
  }

  NoteBlock toDomain() => NoteBlock(
    id: id,
    noteId: noteId,
    type: NoteBlockType.fromFirestore(type),
    order: order,
    content: content,
    language: language,
  );
}
