import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:tutoring/core/router/app_routes.dart';
import 'package:tutoring/features/home/presentation/controllers/home_summary.dart';
import 'package:tutoring/features/videos/domain/entities/class_video.dart';
import 'package:tutoring/features/videos/presentation/screens/video_player_screen.dart';

import 'helpers/fake_repositories.dart';
import 'helpers/screen_sizes.dart';

final _now = DateTime(2026, 11, 10, 9);

List<Override> get _clock => [homeClockProvider.overrideWithValue(() => _now)];

List<ClassVideo> _videos() => [
  sampleVideo(
    id: 'video-loops',
    title: '3주차 반복문 강의: for 문과 while 문을 언제 쓰는지 예제로 비교하기',
    description: 'for 문과 while 문을 예제로 살펴봐요.\n과제는 노트 3주차에 있어요.',
    durationSeconds: 3725,
    createdAt: DateTime(2026, 11, 7, 9),
  ),
  sampleVideo(id: 'video-intro', title: '과제 풀이 짧은 안내', durationSeconds: null),
];

Widget _player(String videoId, {FakeClassVideoRepository? repository}) =>
    buildSignedInApp(
      home: VideoPlayerScreen(classId: 'class-1', videoId: videoId),
      user: tuteeUser,
      classVideoRepository:
          repository ?? FakeClassVideoRepository(videos: _videos()),
      extraOverrides: _clock,
    );

class _Stub extends StatelessWidget {
  const _Stub(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Scaffold(body: Center(child: Text(text)));
}

void main() {
  testAtScreenSizes(
    'shows the player, then the title, upload time, length and description',
    () => _player('video-loops'),
    sizes: TestScreenSizes.allWithNarrowTablet,
    verify: (tester, size) async {
      // The player streams this video's file from the backend.
      expect(
        find.text('http://video.test/api/videos/file-of-video-loops/file'),
        findsOneWidget,
      );
      expect(find.textContaining('3주차 반복문 강의'), findsOneWidget);
      expect(find.text('3일 전 · 1:02:05'), findsOneWidget);
      expect(find.textContaining('과제는 노트 3주차에 있어요.'), findsOneWidget);
      // A focus page: back arrow, no class menu.
      expect(find.byTooltip('영상 목록으로'), findsOneWidget);
      expect(find.byTooltip('클래스 메뉴'), findsNothing);

      final player = tester.getRect(find.byType(FakeVideoPlayer));
      final title = tester.getRect(find.textContaining('3주차 반복문 강의'));
      expect(player.bottom, lessThanOrEqualTo(title.top));
    },
  );

  testWidgets('leaves out what the video does not have', (tester) async {
    await tester.pumpAtSize(_player('video-intro'), TestScreenSizes.phone);

    expect(find.text('과제 풀이 짧은 안내'), findsOneWidget);
    // No length known, so the line under the title is the upload time only;
    // no description written, so there is no card for it.
    expect(find.text('3일 전'), findsOneWidget);
    expect(find.textContaining('과제는'), findsNothing);
  });

  testWidgets('says so when the video is gone', (tester) async {
    await tester.pumpAtSize(_player('video-deleted'), TestScreenSizes.phone);

    expect(find.text('영상을 찾을 수 없어요.'), findsOneWidget);
    expect(find.byType(FakeVideoPlayer), findsNothing);
  });

  testWidgets('a video deleted while it is open closes the player', (
    tester,
  ) async {
    final repository = FakeClassVideoRepository(videos: _videos());
    await tester.pumpAtSize(
      _player('video-intro', repository: repository),
      TestScreenSizes.phone,
    );
    expect(find.byType(FakeVideoPlayer), findsOneWidget);

    await tester.runAsync(
      () => repository.deleteVideo(classId: 'class-1', videoId: 'video-intro'),
    );
    await tester.pumpAndSettle();

    expect(find.byType(FakeVideoPlayer), findsNothing);
    expect(find.text('영상을 찾을 수 없어요.'), findsOneWidget);
  });

  testWidgets('the back arrow of a directly opened video leads to the list', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: AppRoutes.classVideo('class-1', 'video-intro'),
      routes: [
        GoRoute(
          path: AppRoutes.classVideosPath,
          builder: (_, _) => const _Stub('video list'),
        ),
        GoRoute(
          path: AppRoutes.classVideoPath,
          builder:
              (_, state) => VideoPlayerScreen(
                classId: state.pathParameters['classId']!,
                videoId: state.pathParameters['videoId']!,
              ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpAtSize(
      buildSignedInApp(
        router: router,
        user: tuteeUser,
        videos: _videos(),
        extraOverrides: _clock,
      ),
      TestScreenSizes.phone,
    );
    expect(find.text('과제 풀이 짧은 안내'), findsOneWidget);

    await tester.tap(find.byTooltip('영상 목록으로'));
    await tester.pumpAndSettle();

    expect(find.text('video list'), findsOneWidget);
  });
}
