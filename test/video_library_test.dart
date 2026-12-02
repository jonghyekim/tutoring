import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tutoring/features/videos/data/data_sources/video_file_remote_data_source.dart';
import 'package:tutoring/features/videos/data/dtos/class_video_dto.dart';
import 'package:tutoring/features/videos/data/repositories/http_video_file_repository.dart';
import 'package:tutoring/features/videos/domain/entities/class_video.dart';
import 'package:tutoring/features/videos/domain/entities/picked_video.dart';
import 'package:tutoring/features/videos/domain/errors/video_exception.dart';
import 'package:tutoring/features/videos/domain/video_library.dart';
import 'package:tutoring/features/videos/presentation/controllers/video_labels.dart';

import 'helpers/fake_repositories.dart';

final _videosUri = Uri.parse('http://127.0.0.1:8000/api/videos');

/// Shape of `VideoInfo` in backend/app/videos.py.
const _info = {
  'id': '00087ce7c4b34d76a6711452df506ae5',
  'fileName': '3주차 반복문.mp4',
  'sizeBytes': 3139,
  'durationSeconds': 3.008,
  'width': 64,
  'height': 48,
  'hasAudio': true,
  'hasThumbnail': true,
  'createdAt': '2026-12-02T14:09:37.930968+00:00',
};

http.Response _json(Object body, {int status = 200}) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: const {'content-type': 'application/json'},
);

Matcher _videoError(Object message) =>
    isA<VideoException>().having((error) => error.message, 'message', message);

void main() {
  group('VideoFileRemoteDataSource', () {
    test(
      'uploads the file as the raw body and reads what the server found',
      () async {
        late http.BaseRequest sent;
        late List<int> body;
        final dataSource = VideoFileRemoteDataSource(
          videosUri: _videosUri,
          client: MockClient.streaming((request, bodyStream) async {
            sent = request;
            body = await bodyStream.toBytes();
            return http.StreamedResponse(
              Stream.value(utf8.encode(jsonEncode(_info))),
              201,
            );
          }),
        );

        final file = await HttpVideoFileRepository(dataSource).upload(
          PickedVideo(
            name: '3주차 반복문.mp4',
            sizeBytes: 6,
            openRead:
                () => Stream.fromIterable([
                  [1, 2, 3],
                  [4, 5, 6],
                ]),
          ),
        );

        expect(sent.method, 'POST');
        expect(sent.url.path, '/api/videos');
        expect(sent.url.queryParameters, {'fileName': '3주차 반복문.mp4'});
        expect(sent.headers['Content-Type'], 'application/octet-stream');
        expect(sent.contentLength, 6);
        expect(body, [1, 2, 3, 4, 5, 6]);

        expect(file.id, '00087ce7c4b34d76a6711452df506ae5');
        expect(file.fileName, '3주차 반복문.mp4');
        expect(file.sizeBytes, 3139);
        expect(file.durationSeconds, 3.008);
        expect((file.width, file.height), (64, 48));
        expect(file.hasAudio, isTrue);
        expect(file.hasThumbnail, isTrue);
      },
    );

    Future<void> upload(VideoFileRemoteDataSource dataSource) =>
        dataSource.upload(
          fileName: 'lecture.mp4',
          sizeBytes: 3,
          bytes: Stream.value(const [1, 2, 3]),
        );

    test('passes on why the server refused the file', () async {
      final dataSource = VideoFileRemoteDataSource(
        videosUri: _videosUri,
        client: MockClient(
          (_) async => _json({'detail': '영상은 200MB까지 올릴 수 있어요.'}, status: 413),
        ),
      );

      await expectLater(
        upload(dataSource),
        throwsA(_videoError('영상은 200MB까지 올릴 수 있어요.')),
      );
    });

    test('has its own words when the refusal carries none', () async {
      final dataSource = VideoFileRemoteDataSource(
        videosUri: _videosUri,
        client: MockClient((_) async => http.Response('', 500)),
      );

      await expectLater(
        upload(dataSource),
        throwsA(_videoError(contains('영상을 올리지 못했어요'))),
      );
    });

    test('says the backend is off when nothing answers', () async {
      final dataSource = VideoFileRemoteDataSource(
        videosUri: _videosUri,
        client: MockClient((_) async => throw http.ClientException('refused')),
      );

      await expectLater(
        upload(dataSource),
        throwsA(_videoError(contains('백엔드가 켜져 있는지'))),
      );
      await expectLater(
        dataSource.delete('abc'),
        throwsA(_videoError(contains('백엔드가 켜져 있는지'))),
      );
    });

    test('does not trust an answer without an id', () async {
      for (final response in [
        _json({'fileName': 'lecture.mp4'}, status: 201),
        http.Response('<html>', 201),
      ]) {
        final dataSource = VideoFileRemoteDataSource(
          videosUri: _videosUri,
          client: MockClient((_) async => response),
        );
        await expectLater(
          upload(dataSource),
          throwsA(_videoError('영상 서버 응답 형식을 확인할 수 없어요.')),
        );
      }
    });

    test('gives up on an upload that never finishes', () async {
      final never = Completer<http.Response>();
      final dataSource = VideoFileRemoteDataSource(
        videosUri: _videosUri,
        uploadTimeout: const Duration(milliseconds: 20),
        client: MockClient((_) => never.future),
      );

      await expectLater(
        upload(dataSource),
        throwsA(_videoError(contains('시간이 너무 오래'))),
      );
    });

    test('deletes by id; a file that is already gone is fine', () async {
      final requests = <String>[];
      var status = 204;
      final dataSource = VideoFileRemoteDataSource(
        videosUri: _videosUri,
        client: MockClient((request) async {
          requests.add('${request.method} ${request.url.path}');
          return http.Response('', status);
        }),
      );

      await dataSource.delete('abc');
      status = 404;
      await dataSource.delete('abc');
      expect(requests, ['DELETE /api/videos/abc', 'DELETE /api/videos/abc']);

      status = 500;
      await expectLater(
        dataSource.delete('abc'),
        throwsA(_videoError('영상 파일을 지우지 못했어요.')),
      );
    });

    test('builds the addresses the player and the poster load', () {
      final dataSource = VideoFileRemoteDataSource(videosUri: _videosUri);

      expect(
        '${dataSource.fileUri('abc')}',
        'http://127.0.0.1:8000/api/videos/abc/file',
      );
      expect(
        '${dataSource.thumbnailUri('abc')}',
        'http://127.0.0.1:8000/api/videos/abc/thumbnail',
      );
    });
  });

  group('VideoLibrary', () {
    final now = DateTime(2026, 12, 3, 10);

    VideoLibrary library(
      FakeVideoFileRepository files,
      FakeClassVideoRepository videos,
    ) => VideoLibrary(files: files, videos: videos, clock: () => now);

    test('a failed upload lists nothing', () async {
      final files = FakeVideoFileRepository(uploadError: '서버가 꺼져 있어요.');
      final videos = FakeClassVideoRepository();

      await expectLater(
        library(files, videos).add(
          classId: 'class-1',
          userId: 'tutor-1',
          title: '강의',
          description: '',
          file: samplePickedVideo(),
        ),
        throwsA(_videoError('서버가 꺼져 있어요.')),
      );
      expect(videos.videos, isEmpty);
    });

    test(
      'a file the class cannot list is taken off the server again',
      () async {
        final files = FakeVideoFileRepository();
        final videos = FakeClassVideoRepository(failWrites: true);

        await expectLater(
          library(files, videos).add(
            classId: 'class-1',
            userId: 'tutor-1',
            title: '강의',
            description: '',
            file: samplePickedVideo(),
          ),
          throwsA(_videoError(contains('영상 정보를 저장하지 못했어요'))),
        );
        expect(files.deleted, ['file-new-1']);

        // Still the same message when the cleanup fails as well.
        files.failDeletes = true;
        await expectLater(
          library(files, videos).add(
            classId: 'class-1',
            userId: 'tutor-1',
            title: '강의',
            description: '',
            file: samplePickedVideo(),
          ),
          throwsA(_videoError(contains('영상 정보를 저장하지 못했어요'))),
        );
      },
    );

    test('a video that cannot be taken off the list keeps its file', () async {
      final video = sampleVideo(id: 'video-1');
      final files = FakeVideoFileRepository();
      final videos = FakeClassVideoRepository(
        videos: [video],
        failWrites: true,
      );

      await expectLater(library(files, videos).remove(video), throwsStateError);
      expect(files.deleted, isEmpty);
    });
  });

  group('ClassVideo', () {
    test('the stored document carries every field the rules check', () {
      final video = sampleVideo(
        id: 'video-1',
        description: 'for 문부터',
        fileId: '00087ce7c4b34d76a6711452df506ae5',
      );
      final dto = ClassVideoDto.fromDomain(video);

      expect(dto.toFirestore(), {
        'classId': 'class-1',
        'title': '3주차 반복문 강의',
        'description': 'for 문부터',
        'fileId': '00087ce7c4b34d76a6711452df506ae5',
        'fileName': 'video-1.mp4',
        'sizeBytes': 24 * 1024 * 1024,
        'durationSeconds': 754.0,
        'width': 1280,
        'height': 720,
        'hasAudio': true,
        'hasThumbnail': false,
        'createdBy': 'tutor-1',
        'createdAt': Timestamp.fromDate(testDate),
        'updatedAt': Timestamp.fromDate(testDate),
      });
      expect(dto.toDomain()!.fileId, video.fileId);
    });

    test('a title is required', () {
      expect(ClassVideo.titleError('  '), isNotNull);
      expect(ClassVideo.titleError('3주차'), isNull);
    });

    test('the frame takes the shape of the video, 16:9 when unknown', () {
      expect(
        sampleVideo(id: 'a', width: 720, height: 1280).aspectRatio,
        0.5625,
      );
      expect(sampleVideo(id: 'b', width: 0, height: 0).aspectRatio, 16 / 9);
    });
  });

  group('PickedVideo', () {
    test('accepts the types and sizes the backend accepts', () {
      for (final name in ['a.mp4', 'b.MOV', 'c.m4v', '강의 3주차.webm']) {
        expect(samplePickedVideo(name: name).error, isNull, reason: name);
      }
      for (final name in ['a.pdf', 'b.avi', 'mp4', 'c.mp4.exe']) {
        expect(samplePickedVideo(name: name).error, isNotNull, reason: name);
      }
      expect(samplePickedVideo(sizeBytes: 0).error, isNotNull);
      expect(samplePickedVideo(sizeBytes: PickedVideo.maxBytes).error, isNull);
      expect(
        samplePickedVideo(sizeBytes: PickedVideo.maxBytes + 1).error,
        '영상은 200MB까지 올릴 수 있어요.',
      );
    });

    test('suggests the file name without its extension as the title', () {
      expect(samplePickedVideo(name: '3주차 반복문.mp4').suggestedTitle, '3주차 반복문');
      expect(
        samplePickedVideo(name: 'lecture.final.mov').suggestedTitle,
        'lecture.final',
      );
      expect(samplePickedVideo(name: '.mp4').suggestedTitle, '.mp4');
    });
  });

  test('labels write lengths and sizes the short way', () {
    expect(videoTimeLabel(Duration.zero), '0:00');
    expect(videoTimeLabel(const Duration(seconds: 42)), '0:42');
    expect(videoTimeLabel(const Duration(minutes: 12, seconds: 5)), '12:05');
    expect(
      videoTimeLabel(const Duration(hours: 1, minutes: 2, seconds: 3)),
      '1:02:03',
    );
    expect(videoDurationLabel(null), isNull);
    expect(videoDurationLabel(0), isNull);
    expect(videoDurationLabel(3.008), '0:03');
    expect(videoDurationLabel(754), '12:34');
    expect(fileSizeLabel(900 * 1024), '900KB');
    expect(fileSizeLabel(1), '1KB');
    expect(fileSizeLabel(24 * 1024 * 1024), '24MB');
    expect(fileSizeLabel((23.44 * 1024 * 1024).round()), '23.4MB');
    expect(fileSizeLabel(3 * 1024 * 1024 * 1024 ~/ 2), '1.5GB');
  });
}
