import 'package:tutoring/features/ai_assistant/domain/entities/ai_chat_message.dart';

class AiChatRequestDto {
  const AiChatRequestDto({
    required this.noteTitle,
    required this.noteContent,
    required this.selectedText,
    required this.question,
    required this.history,
  });

  final String noteTitle;
  final String noteContent;
  final String? selectedText;
  final String question;
  final List<AiChatMessage> history;

  Map<String, Object?> toJson() => <String, Object?>{
    'noteTitle': noteTitle,
    'noteContent': noteContent,
    'selectedText': selectedText,
    'question': question,
    'history': <Map<String, String>>[
      for (final message in history)
        <String, String>{
          'role': message.role == AiChatRole.user ? 'user' : 'assistant',
          'content': message.content,
        },
    ],
  };
}
