import 'package:tutoring/features/ai_assistant/domain/entities/ai_chat_message.dart';

abstract interface class AiAssistantRepository {
  Future<String> ask({
    required String noteTitle,
    required String noteContent,
    required String? selectedText,
    required String question,
    required List<AiChatMessage> history,
  });
}
