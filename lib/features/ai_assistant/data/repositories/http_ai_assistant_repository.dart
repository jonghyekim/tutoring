import 'package:tutoring/features/ai_assistant/data/data_sources/ai_assistant_remote_data_source.dart';
import 'package:tutoring/features/ai_assistant/data/dtos/ai_chat_request_dto.dart';
import 'package:tutoring/features/ai_assistant/domain/entities/ai_chat_message.dart';
import 'package:tutoring/features/ai_assistant/domain/repositories/ai_assistant_repository.dart';

class HttpAiAssistantRepository implements AiAssistantRepository {
  const HttpAiAssistantRepository(this._remoteDataSource);

  final AiAssistantRemoteDataSource _remoteDataSource;

  @override
  Future<String> ask({
    required String noteTitle,
    required String noteContent,
    required String? selectedText,
    required String question,
    required List<AiChatMessage> history,
  }) => _remoteDataSource.ask(
    AiChatRequestDto(
      noteTitle: noteTitle,
      noteContent: noteContent,
      selectedText: selectedText,
      question: question,
      history: history,
    ),
  );
}
