import 'package:tutoring/features/notes/domain/entities/note_block.dart';
import 'package:tutoring/features/notes/domain/entities/study_note.dart';

const aiNoteContentLimit = 12000;

String buildAiNoteContent(StudyNote note, List<NoteBlock> blocks) {
  final buffer = StringBuffer();
  if (note.summary.trim().isNotEmpty) {
    buffer.writeln(note.summary.trim());
    buffer.writeln();
  }
  for (final block in blocks) {
    final content = block.content.trim();
    if (content.isEmpty) continue;
    final label = switch (block.type) {
      NoteBlockType.code => '[코드${_languageLabel(block.language)}]',
      NoteBlockType.quote => '[인용]',
      NoteBlockType.callout => '[참고]',
      NoteBlockType.heading ||
      NoteBlockType.heading2 ||
      NoteBlockType.heading3 => '[제목]',
      _ => '',
    };
    if (label.isNotEmpty) buffer.writeln(label);
    buffer.writeln(content);
    buffer.writeln();
    if (buffer.length >= aiNoteContentLimit) break;
  }
  final result = buffer.toString().trim();
  if (result.length <= aiNoteContentLimit) return result;
  const marker = '\n[이후 내용 생략]';
  return '${result.substring(0, aiNoteContentLimit - marker.length)}$marker';
}

String _languageLabel(String? language) {
  final value = language?.trim();
  return value == null || value.isEmpty ? '' : ' · $value';
}
