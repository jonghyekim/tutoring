import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tutoring/core/config/ai_config.dart';
import 'package:tutoring/features/ai_assistant/data/data_sources/ai_assistant_remote_data_source.dart';
import 'package:tutoring/features/ai_assistant/data/repositories/http_ai_assistant_repository.dart';
import 'package:tutoring/features/ai_assistant/domain/repositories/ai_assistant_repository.dart';

final aiAssistantRepositoryProvider = Provider<AiAssistantRepository>((ref) {
  final dataSource = AiAssistantRemoteDataSource(
    chatUri: AiConfig.chatUri,
    idTokenProvider: () async => FirebaseAuth.instance.currentUser?.getIdToken(),
  );
  ref.onDispose(dataSource.close);
  return HttpAiAssistantRepository(dataSource);
});
