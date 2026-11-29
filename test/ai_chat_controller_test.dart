import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:tutoring/features/ai_assistant/domain/entities/ai_chat_message.dart';
import 'package:tutoring/features/ai_assistant/domain/errors/ai_assistant_exception.dart';
import 'package:tutoring/features/ai_assistant/domain/repositories/ai_assistant_repository.dart';
import 'package:tutoring/features/ai_assistant/presentation/controllers/ai_chat_controller.dart';
import 'package:tutoring/features/ai_assistant/presentation/controllers/ai_note_context.dart';
import 'package:tutoring/features/notes/domain/entities/note_block.dart';

import 'helpers/fake_repositories.dart';

void main() {
  test('selected text and recent history are sent with consecutive questions', () async {
    final repository = FakeAiAssistantRepository(answer: '설명입니다.');
    final controller = AiChatController(repository);
    controller.useSelectedText('3×3 행렬');

    await controller.ask(
      noteTitle: '호모그래피',
      noteContent: '호모그래피는 3×3 행렬로 표현된다.',
      question: '왜 3×3이야?',
    );
    await controller.ask(
      noteTitle: '호모그래피',
      noteContent: '호모그래피는 3×3 행렬로 표현된다.',
      question: '예시도 보여줘',
    );

    expect(repository.requests, hasLength(2));
    expect(repository.requests.first['selectedText'], '3×3 행렬');
    expect(repository.requests.first['history'], isEmpty);
    final history = repository.requests.last['history']! as List<AiChatMessage>;
    expect(history, hasLength(2));
    expect(history.first.role, AiChatRole.user);
    expect(history.last.role, AiChatRole.assistant);
    expect(controller.state.messages, hasLength(4));
    expect(controller.state.isLoading, isFalse);
  });

  test('server failure becomes a Korean user-facing error', () async {
    final controller = AiChatController(
      FakeAiAssistantRepository(
        error: const AiAssistantException('Gemini API 연결 상태를 확인해주세요.'),
      ),
    );

    await controller.ask(
      noteTitle: '노트',
      noteContent: '내용',
      question: '질문',
    );

    expect(controller.state.errorMessage, contains('Gemini'));
    expect(controller.state.isLoading, isFalse);
    expect(controller.state.messages.single.role, AiChatRole.user);
  });

  test('a second request is ignored while an answer is loading', () async {
    final repository = _PendingAiAssistantRepository();
    final controller = AiChatController(repository);

    final firstRequest = controller.ask(
      noteTitle: '노트',
      noteContent: '내용',
      question: '첫 번째 질문',
    );
    await Future<void>.delayed(Duration.zero);
    await controller.ask(
      noteTitle: '노트',
      noteContent: '내용',
      question: '두 번째 질문',
    );

    expect(controller.state.isLoading, isTrue);
    expect(repository.callCount, 1);
    repository.answer.complete('첫 번째 답변');
    await firstRequest;
    expect(controller.state.isLoading, isFalse);
    expect(controller.state.messages, hasLength(2));
  });

  test('note context is bounded before it leaves the app', () {
    final note = sampleNote(id: 'note-2', week: 2);
    final longText = '가' * (aiNoteContentLimit + 1000);
    final blocks = sampleBlocks()
      ..insert(
        0,
        NoteBlock(
          id: 'long',
          noteId: 'note-2',
          type: NoteBlockType.paragraph,
          order: 0,
          content: longText,
          language: null,
        ),
      );

    final context = buildAiNoteContent(note, blocks);

    expect(context.length, lessThanOrEqualTo(aiNoteContentLimit));
    expect(context, endsWith('[이후 내용 생략]'));
  });
}

class _PendingAiAssistantRepository implements AiAssistantRepository {
  final Completer<String> answer = Completer<String>();
  int callCount = 0;

  @override
  Future<String> ask({
    required String noteTitle,
    required String noteContent,
    required String? selectedText,
    required String question,
    required List<AiChatMessage> history,
  }) {
    callCount += 1;
    return answer.future;
  }
}
