import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:tutoring/features/videos/data/dtos/video_file_dto.dart';
import 'package:tutoring/features/videos/data/dtos/video_summary_dto.dart';
import 'package:tutoring/features/videos/domain/errors/video_exception.dart';

/// Talks to the video endpoints of the project's FastAPI server
/// (backend/app/videos.py). The file is sent as the raw request body.
class VideoFileRemoteDataSource {
  VideoFileRemoteDataSource({
    required this.videosUri,
    http.Client? client,
    this.uploadTimeout = const Duration(minutes: 10),
    this.timeout = const Duration(seconds: 15),
  }) : _client = client ?? http.Client();

  /// `<server>/api/videos`.
  final Uri videosUri;

  /// A large file on a slow connection takes minutes.
  final Duration uploadTimeout;
  final Duration timeout;
  final http.Client _client;

  static const _unreachable = VideoException(
    '영상 서버에 연결할 수 없어요. 백엔드가 켜져 있는지 확인해주세요.',
  );

  Uri _videoUri(String fileId, [String? part]) => videosUri.replace(
    pathSegments: [...videosUri.pathSegments, fileId, if (part != null) part],
  );

  Uri fileUri(String fileId) => _videoUri(fileId, 'file');

  Uri thumbnailUri(String fileId) => _videoUri(fileId, 'thumbnail');

  Future<VideoFileDto> upload({
    required String fileName,
    required int sizeBytes,
    required Stream<List<int>> bytes,
  }) async {
    final request =
        http.StreamedRequest(
            'POST',
            videosUri.replace(queryParameters: {'fileName': fileName}),
          )
          ..headers['Content-Type'] = 'application/octet-stream'
          ..contentLength = sizeBytes;
    final reading = bytes.listen(
      request.sink.add,
      onError: request.sink.addError,
      onDone: request.sink.close,
      cancelOnError: true,
    );
    try {
      final response = await http.Response.fromStream(
        await _client.send(request).timeout(uploadTimeout),
      );
      final body = _decodeBody(response);
      if (response.statusCode != 201) {
        throw VideoException(_detail(body) ?? '영상을 올리지 못했어요. 잠시 후 다시 시도해주세요.');
      }
      return VideoFileDto.fromJson(body);
    } on TimeoutException {
      throw const VideoException('영상을 올리는 데 시간이 너무 오래 걸려요. 다시 시도해주세요.');
    } on http.ClientException {
      throw _unreachable;
    } on FormatException {
      throw const VideoException('영상 서버 응답 형식을 확인할 수 없어요.');
    } finally {
      await reading.cancel();
    }
  }

  /// Removes the file; one that is already gone counts as removed.
  Future<void> delete(String fileId) async {
    try {
      final response = await _client.delete(_videoUri(fileId)).timeout(timeout);
      if (response.statusCode == 204 || response.statusCode == 404) return;
      throw const VideoException('영상 파일을 지우지 못했어요.');
    } on TimeoutException {
      throw _unreachable;
    } on http.ClientException {
      throw _unreachable;
    }
  }

  /// Where the AI summary stands (`GET .../summary`).
  Future<VideoSummaryDto> summary(String fileId) =>
      _summary(_client.get(_videoUri(fileId, 'summary')));

  /// Starts the summary job (`POST .../summary`); answers like [summary].
  Future<VideoSummaryDto> requestSummary(String fileId) =>
      _summary(_client.post(_videoUri(fileId, 'summary')));

  Future<VideoSummaryDto> _summary(Future<http.Response> request) async {
    try {
      final response = await request.timeout(timeout);
      final body = _decodeBody(response);
      if (response.statusCode != 200) {
        throw VideoException(_detail(body) ?? '요약을 요청하지 못했어요. 잠시 후 다시 시도해주세요.');
      }
      return VideoSummaryDto.fromJson(body);
    } on TimeoutException {
      throw _unreachable;
    } on http.ClientException {
      throw _unreachable;
    } on FormatException {
      throw const VideoException('영상 서버 응답 형식을 확인할 수 없어요.');
    }
  }

  Map<String, dynamic> _decodeBody(http.Response response) {
    final text = utf8.decode(response.bodyBytes, allowMalformed: true);
    if (text.trim().isEmpty) return <String, dynamic>{};
    final decoded = jsonDecode(text);
    return decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
  }

  String? _detail(Map<String, dynamic> body) {
    final detail = body['detail'];
    return detail is String && detail.trim().isNotEmpty ? detail.trim() : null;
  }

  void close() => _client.close();
}
