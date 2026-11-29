import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tutoring/features/ai_assistant/data/ai_assistant_data_providers.dart';
import 'package:tutoring/features/ai_assistant/domain/entities/ai_chat_message.dart';
import 'package:tutoring/features/ai_assistant/domain/errors/ai_assistant_exception.dart';
import 'package:tutoring/features/ai_assistant/domain/repositories/ai_assistant_repository.dart';

typedef AiChatSessionKey = ({
  String userId,
  String classId,
  String noteId,
});

class AiChatState {
  const AiChatState({
    this.messages = const <AiChatMessage>[],
    this.isLoading = false,
    this.errorMessage,
    this.selectedText,
  });

  final List<AiChatMessage> messages;
  final bool isLoading;
  final String? errorMessage;
  final String? selectedText;

  AiChatState copyWith({
    List<AiChatMessage>? messages,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    String? selectedText,
    bool clearSelectedText = false,
  }) => AiChatState(
    messages: messages ?? this.messages,
    isLoading: isLoading ?? this.isLoading,
    errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
    selectedText:
        clearSelectedText ? null : selectedText ?? this.selectedText,
  );
}

final aiChatControllerProvider = StateNotifierProvider.autoDispose.family<
  AiChatController,
  AiChatState,
  AiChatSessionKey
>((ref, key) {
  return AiChatController(ref.watch(aiAssistantRepositoryProvider));
});

class AiChatController extends StateNotifier<AiChatState> {
  AiChatController(this._repository) : super(const AiChatState());

  static const maxHistoryMessages = 8;
  static const maxQuestionLength = 1200;
  static const maxSelectedTextLength = 4000;

  final AiAssistantRepository _repository;

  void useSelectedText(String? value) {
    final selected = value?.trim();
    if (selected == null || selected.isEmpty) {
      state = state.copyWith(clearSelectedText: true);
      return;
    }
    state = state.copyWith(
      selectedText:
          selected.length <= maxSelectedTextLength
              ? selected
              : selected.substring(0, maxSelectedTextLength),
    );
  }

  void clearSelectedText() => state = state.copyWith(clearSelectedText: true);

  void clearError() => state = state.copyWith(clearError: true);

  Future<void> ask({
    required String noteTitle,
    required String noteContent,
    required String question,
  }) async {
    if (state.isLoading) return;
    final trimmed = question.trim();
    if (trimmed.isEmpty) return;
    if (trimmed.length > maxQuestionLength) {
      state = state.copyWith(
        errorMessage: '질문은 $maxQuestionLength자 이내로 입력해주세요.',
      );
      return;
    }

    final previousMessages = state.messages;
    final history = previousMessages.length <= maxHistoryMessages
        ? previousMessages
        : previousMessages.sublist(
            previousMessages.length - maxHistoryMessages,
          );
    final userMessage = AiChatMessage(
      role: AiChatRole.user,
      content: trimmed,
    );
    state = state.copyWith(
      messages: <AiChatMessage>[...previousMessages, userMessage],
      isLoading: true,
      clearError: true,
    );
    try {
      final answer = await _repository.ask(
        noteTitle: noteTitle,
        noteContent: noteContent,
        selectedText: state.selectedText,
        question: trimmed,
        history: history,
      );
      state = state.copyWith(
        messages: <AiChatMessage>[
          ...state.messages,
          AiChatMessage(role: AiChatRole.assistant, content: answer),
        ],
        isLoading: false,
        clearError: true,
      );
    } on AiAssistantException catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: error.message,
      );
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'AI에게 질문하는 중 문제가 발생했어요. 다시 시도해주세요.',
      );
    }
  }
}
