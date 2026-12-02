import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tutoring/features/home/presentation/controllers/home_summary.dart';
import 'package:tutoring/features/videos/data/data_sources/video_file_remote_data_source.dart';
import 'package:tutoring/features/videos/data/dtos/video_summary_dto.dart';
import 'package:tutoring/features/videos/data/repositories/http_video_file_repository.dart';
import 'package:tutoring/features/videos/domain/entities/class_video.dart';
import 'package:tutoring/features/videos/domain/entities/video_summary.dart';
import 'package:tutoring/features/videos/domain/errors/video_exception.dart';
import 'package:tutoring/features/videos/presentation/controllers/video_summary_controller.dart';
import 'package:tutoring/features/videos/presentation/screens/video_player_screen.dart';
import 'package:tutoring/features/videos/presentation/widgets/video_summary_card.dart';

import 'helpers/fake_repositories.dart';
import 'helpers/screen_sizes.dart';

const _fileId = 'file-of-video-loops';

/// In the shape the backend asks the model for.
const _summaryText = '''한 줄 요약
파이썬의 for 문과 while 문을 언제 쓰는지 예제로 비교한다.

핵심 내용
• for 문은 리스트나 문자열의 값을 처음부터 끝까지 하나씩 꺼내며 반복한다.
• 횟수가 정해져 있으면 range 함수와 함께 쓴다. range(5)는 0부터 4까지 다섯 번이다.
• while 문은 조건이 참인 동안 반복하므로, 조건을 바꾸는 코드가 없으면 무한 반복에 빠진다.

기억할 용어
• break: 반복문을 즉시 끝낸다.
• continue: 이번 차례만 건너뛴다.

과제·공지
• 구구단을 출력하는 프로그램을 for 문으로 만들어 오기.''';

const _done = VideoSummary(status: VideoSummaryStatus.done, text: _summaryText);

VideoSummary _transcribing(double progress) =>
    VideoSummary(status: VideoSummaryStatus.transcribing, progress: progress);

List<Override> get _clock => [
  homeClockProvider.overrideWithValue(() => DateTime(2026, 11, 10, 9)),
];

Widget _player(FakeVideoFileRepository files, {ClassVideo? video}) =>
    buildSignedInApp(
      home: const VideoPlayerScreen(classId: 'class-1', videoId: 'video-loops'),
      user: tuteeUser,
      videos: [
        video ??
            sampleVideo(
              id: 'video-loops',
              description: 'for 문과 while 문을 예제로 살펴봐요.',
            ),
      ],
      videoFileRepository: files,
      extraOverrides: _clock,
    );

/// Lets the next poll happen and its answer arrive.
Future<void> _nextPoll(WidgetTester tester) async {
  await tester.pump(VideoSummaryController.pollInterval);
  await tester.pump();
}

Future<void> _press(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(VideoSummaryCard.requestButtonKey));
  await tester.pump();
  await tester.tap(find.byKey(VideoSummaryCard.requestButtonKey));
  await tester.pump();
  await tester.pump();
}

String _shownSummary(WidgetTester tester) =>
    tester
        .widget<SelectableText>(find.byKey(VideoSummaryCard.textKey))
        .textSpan!
        .toPlainText();

http.Response _json(Object body, {int status = 200}) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: const {'content-type': 'application/json'},
);

void main() {
  group('AI 요약 card', () {
    testAtScreenSizes(
      'only offers the button until a student asks',
      () => _player(FakeVideoFileRepository()),
      sizes: TestScreenSizes.allWithNarrowTablet,
      verify: (tester, size) async {
        expect(find.text('AI 요약'), findsOneWidget);
        expect(find.textContaining('영상에서 말한 내용을 AI가 정리해줘요.'), findsOneWidget);
        expect(find.text('요약 요청하기'), findsOneWidget);
        expect(find.byKey(VideoSummaryCard.textKey), findsNothing);
        // Under the description, the last thing on the page.
        final description = tester.getRect(
          find.text('for 문과 while 문을 예제로 살펴봐요.'),
        );
        final card = tester.getRect(find.byType(VideoSummaryCard));
        expect(description.bottom, lessThan(card.top));
      },
    );

    testWidgets('opening the page looks but starts nothing', (tester) async {
      final files = FakeVideoFileRepository();
      await tester.pumpAtSize(_player(files), TestScreenSizes.phone);

      expect(files.summaryChecks, 1);
      expect(files.summaryRequests, isEmpty);
      // And it does not keep asking while nothing is running.
      await _nextPoll(tester);
      expect(files.summaryChecks, 1);
    });

    testAtScreenSizes(
      'shows a summary somebody already asked for, titles in bold',
      () => _player(FakeVideoFileRepository()..summaries[_fileId] = _done),
      sizes: TestScreenSizes.allWithNarrowTablet,
      verify: (tester, size) async {
        expect(_shownSummary(tester), _summaryText);
        expect(find.byKey(VideoSummaryCard.requestButtonKey), findsNothing);
        // The card ends with the summary: no footnote under it.
        expect(find.textContaining('Whisper'), findsNothing);

        final spans =
            tester
                .widget<SelectableText>(find.byKey(VideoSummaryCard.textKey))
                .textSpan!
                .children!
                .cast<TextSpan>();
        final bold = [
          for (final span in spans)
            if (span.style?.fontWeight == FontWeight.w800) span.text!.trim(),
        ];
        expect(bold, ['한 줄 요약', '핵심 내용', '기억할 용어', '과제·공지']);
      },
    );

    for (final size in TestScreenSizes.all) {
      testWidgets(
        'follows the job from the request to the summary · ${size.width.toInt()}',
        (tester) async {
          final files = FakeVideoFileRepository();
          await tester.pumpAtSize(_player(files), size);

          await _press(tester);
          expect(files.summaryRequests, [_fileId]);
          expect(find.text('영상의 말소리를 받아쓰는 중이에요.'), findsOneWidget);
          expect(find.byKey(VideoSummaryCard.requestButtonKey), findsNothing);
          expect(find.textContaining('나갔다 와도 계속 진행돼요'), findsOneWidget);
          expect(tester.takeException(), isNull);

          files.summaries[_fileId] = _transcribing(0.42);
          await _nextPoll(tester);
          expect(find.text('영상의 말소리를 받아쓰는 중이에요. 42%'), findsOneWidget);
          expect(
            tester
                .widget<LinearProgressIndicator>(
                  find.byType(LinearProgressIndicator),
                )
                .value,
            0.42,
          );

          files.summaries[_fileId] = const VideoSummary(
            status: VideoSummaryStatus.summarizing,
          );
          await _nextPoll(tester);
          expect(find.text('받아쓴 내용을 요약하는 중이에요.'), findsOneWidget);
          expect(
            tester
                .widget<LinearProgressIndicator>(
                  find.byType(LinearProgressIndicator),
                )
                .value,
            isNull,
          );

          files.summaries[_fileId] = _done;
          await _nextPoll(tester);
          expect(_shownSummary(tester), _summaryText);
          expect(find.byType(LinearProgressIndicator), findsNothing);
          expect(tester.takeException(), isNull);

          // Done: the server is left alone.
          final checks = files.summaryChecks;
          await _nextPoll(tester);
          expect(files.summaryChecks, checks);
          expect(files.summaryRequests, [_fileId]);
        },
      );
    }

    testWidgets('joins a job another student started', (tester) async {
      final files =
          FakeVideoFileRepository()..summaries[_fileId] = _transcribing(0.1);
      await tester.pumpAtSize(_player(files), TestScreenSizes.phone);

      expect(find.text('영상의 말소리를 받아쓰는 중이에요. 10%'), findsOneWidget);

      files.summaries[_fileId] = _done;
      await _nextPoll(tester);
      expect(_shownSummary(tester), _summaryText);
      expect(files.summaryRequests, isEmpty);
    });

    testWidgets('says when it waits for another video', (tester) async {
      final files =
          FakeVideoFileRepository()
            ..summaries[_fileId] = const VideoSummary(
              status: VideoSummaryStatus.queued,
            );
      await tester.pumpAtSize(_player(files), TestScreenSizes.phone);

      expect(find.text('다른 영상을 받아쓰는 중이라 순서를 기다리고 있어요.'), findsOneWidget);
    });

    testWidgets('shows why the server failed and lets the student ask again', (
      tester,
    ) async {
      final files =
          FakeVideoFileRepository()
            ..summaries[_fileId] = const VideoSummary(
              status: VideoSummaryStatus.failed,
              message: '받아쓰기는 끝났지만 AI API 키가 없어 요약하지 못했어요.',
            );
      await tester.pumpAtSize(_player(files), TestScreenSizes.phone);

      expect(find.text('받아쓰기는 끝났지만 AI API 키가 없어 요약하지 못했어요.'), findsOneWidget);
      expect(find.text('다시 요청하기'), findsOneWidget);

      await _press(tester);
      expect(files.summaryRequests, [_fileId]);
      expect(find.text('영상의 말소리를 받아쓰는 중이에요.'), findsOneWidget);
      expect(find.textContaining('AI API 키가 없어'), findsNothing);
    });

    testWidgets('with the server off it explains and keeps the button', (
      tester,
    ) async {
      final files =
          FakeVideoFileRepository()
            ..summaryError = '영상 서버에 연결할 수 없어요. 백엔드가 켜져 있는지 확인해주세요.';
      await tester.pumpAtSize(_player(files), TestScreenSizes.phone);
      // The quiet first look failed; nothing is said about it yet.
      expect(find.text('요약 요청하기'), findsOneWidget);
      expect(find.textContaining('백엔드가 켜져 있는지'), findsNothing);

      await _press(tester);
      expect(find.textContaining('백엔드가 켜져 있는지'), findsOneWidget);
      expect(find.text('다시 요청하기'), findsOneWidget);

      files.summaryError = null;
      await _press(tester);
      expect(find.text('영상의 말소리를 받아쓰는 중이에요.'), findsOneWidget);
    });

    testWidgets('gives up when the server disappears in the middle', (
      tester,
    ) async {
      final files = FakeVideoFileRepository();
      await tester.pumpAtSize(_player(files), TestScreenSizes.phone);
      await _press(tester);

      files.summaryError = '영상 서버에 연결할 수 없어요. 백엔드가 켜져 있는지 확인해주세요.';
      // One missed answer is not the end.
      await _nextPoll(tester);
      await _nextPoll(tester);
      expect(find.text('영상의 말소리를 받아쓰는 중이에요.'), findsOneWidget);

      await _nextPoll(tester);
      expect(find.textContaining('백엔드가 켜져 있는지'), findsOneWidget);
      expect(find.text('다시 요청하기'), findsOneWidget);
      final checks = files.summaryChecks;
      await _nextPoll(tester);
      expect(files.summaryChecks, checks);
    });

    testWidgets('a short hiccup does not interrupt the job', (tester) async {
      final files = FakeVideoFileRepository();
      await tester.pumpAtSize(_player(files), TestScreenSizes.phone);
      await _press(tester);

      files.summaryError = '잠깐 끊김';
      await _nextPoll(tester);
      files
        ..summaryError = null
        ..summaries[_fileId] = _done;
      await _nextPoll(tester);

      expect(_shownSummary(tester), _summaryText);
    });

    testWidgets('a silent video cannot be summarised', (tester) async {
      final files = FakeVideoFileRepository();
      await tester.pumpAtSize(
        _player(files, video: sampleVideo(id: 'video-loops', hasAudio: false)),
        TestScreenSizes.phone,
      );

      expect(find.text('소리가 없는 영상이라 요약할 수 없어요.'), findsOneWidget);
      expect(find.byKey(VideoSummaryCard.requestButtonKey), findsNothing);
    });
  });

  group('summary calls to the backend', () {
    final videosUri = Uri.parse('http://127.0.0.1:8000/api/videos');

    test('GET looks, POST asks; both read the same answer', () async {
      final requests = <String>[];
      final repository = HttpVideoFileRepository(
        VideoFileRemoteDataSource(
          videosUri: videosUri,
          client: MockClient((request) async {
            requests.add('${request.method} ${request.url.path}');
            return _json(
              request.method == 'GET'
                  ? {
                    'status': 'done',
                    'progress': null,
                    'summary': ' 한 줄 요약\n반복문 ',
                    'message': null,
                    'createdAt': '2026-12-03T01:00:00+00:00',
                  }
                  : {'status': 'transcribing', 'progress': 0.25},
            );
          }),
        ),
      );

      final looked = await repository.summary('abc');
      final asked = await repository.requestSummary('abc');

      expect(requests, [
        'GET /api/videos/abc/summary',
        'POST /api/videos/abc/summary',
      ]);
      expect(looked.status, VideoSummaryStatus.done);
      expect(looked.text, '한 줄 요약\n반복문');
      expect(asked.status, VideoSummaryStatus.transcribing);
      expect(asked.progress, 0.25);
    });

    test('passes on why the server will not summarise', () async {
      final dataSource = VideoFileRemoteDataSource(
        videosUri: videosUri,
        client: MockClient(
          (_) async => _json({'detail': '소리가 없는 영상은 요약할 수 없어요.'}, status: 409),
        ),
      );

      await expectLater(
        dataSource.requestSummary('abc'),
        throwsA(
          isA<VideoException>().having(
            (error) => error.message,
            'message',
            '소리가 없는 영상은 요약할 수 없어요.',
          ),
        ),
      );
    });

    test('says the backend is off when nothing answers', () async {
      final dataSource = VideoFileRemoteDataSource(
        videosUri: videosUri,
        client: MockClient((_) async => throw http.ClientException('refused')),
      );

      await expectLater(
        dataSource.summary('abc'),
        throwsA(
          isA<VideoException>().having(
            (error) => error.message,
            'message',
            contains('백엔드가 켜져 있는지'),
          ),
        ),
      );
    });

    test('reads answers it does not fully understand as "no summary yet"', () {
      VideoSummary read(Map<String, dynamic> json) =>
          VideoSummaryDto.fromJson(json).toDomain();

      expect(read({'status': 'later'}).status, VideoSummaryStatus.none);
      expect(read({}).status, VideoSummaryStatus.none);
      // Done, but without the text it is of no use.
      expect(read({'status': 'done'}).status, VideoSummaryStatus.none);
      expect(
        read({'status': 'done', 'summary': '  '}).status,
        VideoSummaryStatus.none,
      );
      expect(read({'status': 'transcribing', 'progress': 1.7}).progress, 1.0);
      expect(read({'status': 'failed', 'message': ' 키 없음 '}).message, '키 없음');
      for (final status in VideoSummaryStatus.values) {
        expect(VideoSummaryStatus.fromApi(status.apiValue), status);
      }
    });
  });
}
