import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tutoring/core/config/ai_config.dart';
import 'package:tutoring/features/videos/data/data_sources/class_video_remote_data_source.dart';
import 'package:tutoring/features/videos/data/data_sources/video_file_remote_data_source.dart';
import 'package:tutoring/features/videos/data/repositories/firestore_class_video_repository.dart';
import 'package:tutoring/features/videos/data/repositories/http_video_file_repository.dart';
import 'package:tutoring/features/videos/domain/repositories/class_video_repository.dart';
import 'package:tutoring/features/videos/domain/repositories/video_file_repository.dart';

final classVideoRepositoryProvider = Provider<ClassVideoRepository>((ref) {
  return FirestoreClassVideoRepository(
    ClassVideoRemoteDataSource(FirebaseFirestore.instance),
  );
});

/// The video files are kept by the same FastAPI server as the AI assistant
/// (`AI_API_BASE_URL`, http://127.0.0.1:8000 by default).
final videoFileRepositoryProvider = Provider<VideoFileRepository>((ref) {
  final dataSource = VideoFileRemoteDataSource(
    videosUri: Uri.parse('${AiConfig.apiBaseUrl}/api/videos'),
  );
  ref.onDispose(dataSource.close);
  return HttpVideoFileRepository(dataSource);
});
