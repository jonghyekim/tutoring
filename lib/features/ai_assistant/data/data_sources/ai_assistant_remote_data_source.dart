import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:tutoring/features/ai_assistant/data/dtos/ai_chat_request_dto.dart';
import 'package:tutoring/features/ai_assistant/domain/errors/ai_assistant_exception.dart';

class AiAssistantRemoteDataSource {
  AiAssistantRemoteDataSource({
    required this.chatUri,
    required this.idTokenProvider,
    http.Client? client,
    this.timeout = const Duration(seconds: 35),
  }) : _client = client ?? http.Client();

  final Uri chatUri;
  final Future<String?> Function() idTokenProvider;
  final Duration timeout;
  final http.Client _client;

  Future<String> ask(AiChatRequestDto request) async {
    try {
      final idToken = await idTokenProvider();
      if (idToken == null || idToken.trim().isEmpty) {
        throw const AiAssistantException('로그인한 뒤 AI 학습 도우미를 이용해주세요.');
      }
      final response = await _client
          .post(
            chatUri,
            headers: <String, String>{
              'Content-Type': 'application/json; charset=UTF-8',
              'Authorization': 'Bearer $idToken',
            },
            body: jsonEncode(request.toJson()),
          )
          .timeout(timeout);
      final body = _decodeBody(response.body);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw AiAssistantException(_errorMessage(response.statusCode, body));
      }
      final answer = body['answer'];
      if (answer is! String || answer.trim().isEmpty) {
        throw const AiAssistantException('AI가 답변을 만들지 못했어요. 다시 시도해주세요.');
      }
      return answer.trim();
    } on TimeoutException {
      throw const AiAssistantException(
        'AI 서버 응답 시간이 초과됐어요. 잠시 후 다시 시도해주세요.',
      );
    } on AiAssistantException {
      rethrow;
    } on http.ClientException {
      throw const AiAssistantException(
        'AI 서버에 연결할 수 없어요. 백엔드 실행 상태를 확인해주세요.',
      );
    } on FormatException {
      throw const AiAssistantException('AI 서버 응답 형식을 확인할 수 없어요.');
    }
  }

  Map<String, dynamic> _decodeBody(String value) {
    if (value.trim().isEmpty) return <String, dynamic>{};
    final decoded = jsonDecode(value);
    return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
  }

  String _errorMessage(int statusCode, Map<String, dynamic> body) {
    final detail = body['detail'];
    if (detail is String && detail.trim().isNotEmpty) return detail.trim();
    if (statusCode == 503) {
      return 'AI 서비스에 연결할 수 없어요. 잠시 후 다시 시도해주세요.';
    }
    if (statusCode == 504) {
      return 'AI 응답 시간이 초과됐어요. 잠시 후 다시 시도해주세요.';
    }
    return 'AI 요청을 처리하지 못했어요. 잠시 후 다시 시도해주세요.';
  }

  void close() => _client.close();
}
