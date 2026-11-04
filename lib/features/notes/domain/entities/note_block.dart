enum NoteBlockType {
  heading('heading'),
  paragraph('paragraph'),
  code('code'),
  image('image'),
  quote('quote'),
  callout('callout'),
  quiz('quiz');

  const NoteBlockType(this.firestoreValue);

  final String firestoreValue;

  static NoteBlockType fromFirestore(String? value) => switch (value) {
    'heading' => NoteBlockType.heading,
    'code' => NoteBlockType.code,
    'image' => NoteBlockType.image,
    'quote' => NoteBlockType.quote,
    'callout' => NoteBlockType.callout,
    'quiz' => NoteBlockType.quiz,
    _ => NoteBlockType.paragraph,
  };
}

class NoteBlock {
  const NoteBlock({
    required this.id,
    required this.noteId,
    required this.type,
    required this.order,
    required this.content,
    required this.language,
  });

  final String id;
  final String noteId;
  final NoteBlockType type;
  final int order;
  final String content;
  final String? language;
}
