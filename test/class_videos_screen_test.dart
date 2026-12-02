import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:tutoring/core/router/app_routes.dart';
import 'package:tutoring/features/auth/domain/entities/auth_user.dart';
import 'package:tutoring/features/auth/domain/entities/user_role.dart';
import 'package:tutoring/features/home/presentation/controllers/home_summary.dart';
import 'package:tutoring/features/videos/domain/entities/class_video.dart';
import 'package:tutoring/features/videos/domain/entities/picked_video.dart';
import 'package:tutoring/features/videos/presentation/controllers/video_providers.dart';
import 'package:tutoring/features/videos/presentation/screens/class_videos_screen.dart';
import 'package:tutoring/features/videos/presentation/widgets/video_upload_sheet.dart';

import 'helpers/fake_repositories.dart';
import 'helpers/screen_sizes.dart';

/// Three days after the first sample video and one hour after the second.
final _now = DateTime(2026, 11, 10, 9);

List<Override> get _clock => [homeClockProvider.overrideWithValue(() => _now)];

/// A long lecture with a description and a poster, and a short newer clip.
List<ClassVideo> _videos() => [
  sampleVideo(
    id: 'video-loops',
    title: '3주차 반복문 강의',
    description: 'for 문과 while 문을 예제로 살펴봐요.',
    durationSeconds: 3725,
    hasThumbnail: true,
    createdAt: DateTime(2026, 11, 7, 9),
  ),
  sampleVideo(
    id: 'video-intro',
    title: '과제 풀이 짧은 안내',
    durationSeconds: 42,
    sizeBytes: 900 * 1024,
    createdAt: DateTime(2026, 11, 10, 8),
  ),
];

Widget _screen({
  AuthUser user = tuteeUser,
  UserRole role = UserRole.tutee,
  List<ClassVideo>? videos,
  FakeClassVideoRepository? repository,
  FakeVideoFileRepository? files,
  VideoPicker? picker,
  List<String>? log,
}) => buildSignedInApp(
  home: const ClassVideosScreen(classId: 'class-1'),
  user: user,
  role: role,
  classVideoRepository:
      repository ??
      FakeClassVideoRepository(videos: videos ?? _videos(), log: log),
  videoFileRepository: files,
  videoPicker: picker,
  log: log,
  extraOverrides: _clock,
);

Widget _tutorScreen({
  List<ClassVideo>? videos,
  FakeClassVideoRepository? repository,
  FakeVideoFileRepository? files,
  VideoPicker? picker,
  List<String>? log,
}) => _screen(
  user: tutorUser,
  role: UserRole.tutor,
  videos: videos,
  repository: repository,
  files: files,
  picker: picker,
  log: log,
);

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await _settle(tester);
}

Future<void> _openUploadSheet(WidgetTester tester) =>
    _tap(tester, find.byKey(ClassVideosScreen.uploadKey));

Finder _inSheet(Finder matching) =>
    find.descendant(of: find.byType(VideoUploadSheet), matching: matching);

class _Stub extends StatelessWidget {
  const _Stub(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Scaffold(body: Center(child: Text(text)));
}

void main() {
  group('a student', () {
    testAtScreenSizes(
      'sees the class videos, newest first, and cannot change them',
      _screen,
      sizes: TestScreenSizes.allWithNarrowTablet,
      verify: (tester, size) async {
        expect(find.text('파이썬 기초 스터디'), findsOneWidget);
        expect(find.text('영상'), findsOneWidget);
        expect(find.text('튜터가 올린 수업 영상을 볼 수 있어요.'), findsOneWidget);

        expect(find.text('3주차 반복문 강의'), findsOneWidget);
        expect(find.text('for 문과 while 문을 예제로 살펴봐요.'), findsOneWidget);
        // Length on the poster, upload time under the title.
        expect(find.text('1:02:05'), findsOneWidget);
        expect(find.text('0:42'), findsOneWidget);
        expect(find.text('3일 전'), findsOneWidget);
        expect(find.text('1시간 전'), findsOneWidget);
        final newer = tester.getTopLeft(find.text('과제 풀이 짧은 안내')).dy;
        final older = tester.getTopLeft(find.text('3주차 반복문 강의')).dy;
        expect(newer, lessThan(older));

        expect(find.byKey(ClassVideosScreen.uploadKey), findsNothing);
        expect(
          find.byKey(ClassVideosScreen.rowMenuKey('video-loops')),
          findsNothing,
        );
        // File sizes are the tutor's business.
        expect(find.textContaining('MB'), findsNothing);

        final desktop = size.width >= 1200;
        await tester.tap(find.byTooltip(desktop ? '메뉴 열기' : '클래스 메뉴'));
        await tester.pumpAndSettle();
        // The page heading and the highlighted menu entry.
        expect(find.text('영상'), findsNWidgets(2));
        expect(find.text('복습'), findsOneWidget);
      },
    );

    testWidgets('is told when nothing was uploaded yet', (tester) async {
      await tester.pumpAtSize(_screen(videos: const []), TestScreenSizes.phone);

      expect(find.text('아직 올라온 영상이 없어요.'), findsOneWidget);
      expect(find.text('튜터가 영상을 올리면 여기에서 볼 수 있어요.'), findsOneWidget);
    });

    testWidgets('can retry when the list cannot be read', (tester) async {
      final repository = FakeClassVideoRepository(
        videos: _videos(),
        failReads: true,
      );
      await tester.pumpAtSize(
        _screen(repository: repository),
        TestScreenSizes.phone,
      );
      expect(find.text('영상 목록을 불러오지 못했어요.'), findsOneWidget);

      repository.failReads = false;
      await _tap(tester, find.text('다시 시도'));

      expect(find.text('3주차 반복문 강의'), findsOneWidget);
    });

    testWidgets('opens a video from its row', (tester) async {
      final router = GoRouter(
        initialLocation: AppRoutes.classVideos('class-1'),
        routes: [
          GoRoute(
            path: AppRoutes.classVideosPath,
            builder: (_, _) => const ClassVideosScreen(classId: 'class-1'),
          ),
          GoRoute(
            path: AppRoutes.classVideoPath,
            builder:
                (_, state) =>
                    _Stub('player ${state.pathParameters['videoId']}'),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpAtSize(
        buildSignedInApp(
          router: router,
          user: tuteeUser,
          // No poster: a test cannot download one, and leaving the page in
          // the middle of the attempt would be reported as an error.
          videos: [sampleVideo(id: 'video-intro', title: '과제 풀이 짧은 안내')],
          extraOverrides: _clock,
        ),
        TestScreenSizes.phone,
      );

      await _tap(tester, find.byKey(ClassVideosScreen.rowKey('video-intro')));

      expect(find.text('player video-intro'), findsOneWidget);
    });
  });

  group('the class tutor', () {
    testAtScreenSizes(
      'gets the upload button, file sizes and a menu on every row',
      _tutorScreen,
      sizes: TestScreenSizes.allWithNarrowTablet,
      verify: (tester, size) async {
        expect(find.text('수업 영상을 올리면 학생들이 바로 볼 수 있어요.'), findsOneWidget);
        // One button: in the heading, or pinned at the bottom on a phone.
        expect(find.byKey(ClassVideosScreen.uploadKey), findsOneWidget);
        expect(find.text('영상 올리기'), findsOneWidget);
        expect(find.text('3일 전 · 24MB'), findsOneWidget);
        expect(find.text('1시간 전 · 900KB'), findsOneWidget);
        expect(
          find.byKey(ClassVideosScreen.rowMenuKey('video-loops')),
          findsOneWidget,
        );
      },
    );

    testWidgets('is invited to upload the first video', (tester) async {
      await tester.pumpAtSize(
        _tutorScreen(videos: const []),
        TestScreenSizes.phone,
      );

      expect(find.text('첫 수업 영상을 올려보세요.'), findsOneWidget);
    });

    for (final size in TestScreenSizes.all) {
      testWidgets('uploads a video · ${size.width.toInt()}', (tester) async {
        final log = <String>[];
        final repository = FakeClassVideoRepository(log: log);
        final files = FakeVideoFileRepository(log: log);
        await tester.pumpAtSize(
          _tutorScreen(
            repository: repository,
            files: files,
            picker: () async => samplePickedVideo(),
          ),
          size,
        );

        await _openUploadSheet(tester);
        expect(tester.takeException(), isNull);
        expect(_inSheet(find.text('파일 선택')), findsOneWidget);
        expect(_inSheet(find.textContaining('최대 200MB')), findsOneWidget);

        await _tap(tester, find.byKey(VideoUploadSheet.fileFieldKey));
        expect(_inSheet(find.text('3주차 반복문.mp4 · 5MB')), findsOneWidget);
        // The file name is offered as the title.
        expect(_inSheet(find.text('3주차 반복문')), findsOneWidget);

        await tester.enterText(
          find.byKey(VideoUploadSheet.titleFieldKey),
          '  3주차 반복문 강의  ',
        );
        await tester.enterText(
          find.byKey(VideoUploadSheet.descriptionFieldKey),
          'for 문부터 차근차근',
        );
        await _tap(tester, find.byKey(VideoUploadSheet.submitButtonKey));
        expect(tester.takeException(), isNull);

        expect(find.byType(VideoUploadSheet), findsNothing);
        expect(find.text('영상을 올렸어요.'), findsOneWidget);
        expect(find.text('3주차 반복문 강의'), findsOneWidget);
        expect(find.text('1:30'), findsOneWidget);

        // The file goes to the server first, then the class sees it.
        expect(log, ['files.upload:file-new-1', 'videos.save:video-new-1']);
        expect(files.uploads.single.name, '3주차 반복문.mp4');
        final saved = repository.videos.single;
        expect(saved.title, '3주차 반복문 강의');
        expect(saved.description, 'for 문부터 차근차근');
        expect(saved.fileId, 'file-new-1');
        expect(saved.classId, 'class-1');
        expect(saved.createdBy, tutorUser.uid);
        expect(saved.createdAt, _now);
        expect(saved.durationSeconds, 90);
      });
    }

    testWidgets('needs a file and a title', (tester) async {
      final files = FakeVideoFileRepository();
      PickedVideo? next;
      await tester.pumpAtSize(
        _tutorScreen(files: files, picker: () async => next),
        TestScreenSizes.phone,
      );
      await _openUploadSheet(tester);

      await _tap(tester, find.byKey(VideoUploadSheet.submitButtonKey));
      expect(find.text('올릴 영상 파일을 선택해주세요.'), findsOneWidget);

      // Closing the chooser without a file changes nothing.
      await _tap(tester, find.byKey(VideoUploadSheet.fileFieldKey));
      expect(_inSheet(find.text('파일 선택')), findsOneWidget);

      next = samplePickedVideo(name: '강의자료.pdf');
      await _tap(tester, find.byKey(VideoUploadSheet.fileFieldKey));
      expect(find.text('mp4, mov, m4v, webm 영상만 올릴 수 있어요.'), findsOneWidget);
      await _tap(tester, find.byKey(VideoUploadSheet.submitButtonKey));
      expect(find.text('mp4, mov, m4v, webm 영상만 올릴 수 있어요.'), findsOneWidget);

      next = samplePickedVideo(sizeBytes: PickedVideo.maxBytes + 1);
      await _tap(tester, find.byKey(VideoUploadSheet.fileFieldKey));
      expect(find.text('영상은 200MB까지 올릴 수 있어요.'), findsOneWidget);

      next = samplePickedVideo();
      await _tap(tester, find.byKey(VideoUploadSheet.fileFieldKey));
      await tester.enterText(find.byKey(VideoUploadSheet.titleFieldKey), '  ');
      await _tap(tester, find.byKey(VideoUploadSheet.submitButtonKey));
      expect(find.text('영상 제목을 입력해주세요.'), findsOneWidget);

      expect(files.uploads, isEmpty);
      expect(find.byType(VideoUploadSheet), findsOneWidget);
    });

    testWidgets('shows progress and cannot close while uploading', (
      tester,
    ) async {
      final gate = Completer<void>();
      final files = FakeVideoFileRepository()..uploadGate = gate;
      await tester.pumpAtSize(
        _tutorScreen(files: files, picker: () async => samplePickedVideo()),
        TestScreenSizes.phone,
      );
      await _openUploadSheet(tester);
      await _tap(tester, find.byKey(VideoUploadSheet.fileFieldKey));

      await tester.ensureVisible(find.byKey(VideoUploadSheet.submitButtonKey));
      await tester.tap(find.byKey(VideoUploadSheet.submitButtonKey));
      await tester.pump();

      expect(find.text('올리는 중...'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(
        tester
            .widget<IconButton>(
              _inSheet(find.widgetWithIcon(IconButton, Icons.close)),
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<FilledButton>(find.byKey(VideoUploadSheet.submitButtonKey))
            .onPressed,
        isNull,
      );

      gate.complete();
      await _settle(tester);
      expect(find.byType(VideoUploadSheet), findsNothing);
      expect(find.text('영상을 올렸어요.'), findsOneWidget);
    });

    testWidgets('keeps the form open when the server refuses the file', (
      tester,
    ) async {
      final repository = FakeClassVideoRepository();
      final files = FakeVideoFileRepository(
        uploadError: '영상 서버에 연결할 수 없어요. 백엔드가 켜져 있는지 확인해주세요.',
      );
      await tester.pumpAtSize(
        _tutorScreen(
          repository: repository,
          files: files,
          picker: () async => samplePickedVideo(),
        ),
        TestScreenSizes.phone,
      );
      await _openUploadSheet(tester);
      await _tap(tester, find.byKey(VideoUploadSheet.fileFieldKey));

      await _tap(tester, find.byKey(VideoUploadSheet.submitButtonKey));

      expect(
        find.text('영상 서버에 연결할 수 없어요. 백엔드가 켜져 있는지 확인해주세요.'),
        findsOneWidget,
      );
      expect(find.byType(VideoUploadSheet), findsOneWidget);
      expect(repository.videos, isEmpty);

      // The same form works once the server is back.
      files.uploadError = null;
      await _tap(tester, find.byKey(VideoUploadSheet.submitButtonKey));
      expect(find.byType(VideoUploadSheet), findsNothing);
      expect(repository.videos.single.title, '3주차 반복문');
    });

    testWidgets('removes the uploaded file when the class cannot list it', (
      tester,
    ) async {
      final repository = FakeClassVideoRepository(failWrites: true);
      final files = FakeVideoFileRepository();
      await tester.pumpAtSize(
        _tutorScreen(
          repository: repository,
          files: files,
          picker: () async => samplePickedVideo(),
        ),
        TestScreenSizes.phone,
      );
      await _openUploadSheet(tester);
      await _tap(tester, find.byKey(VideoUploadSheet.fileFieldKey));

      await _tap(tester, find.byKey(VideoUploadSheet.submitButtonKey));

      expect(find.text('영상 정보를 저장하지 못했어요. 잠시 후 다시 시도해주세요.'), findsOneWidget);
      expect(find.byType(VideoUploadSheet), findsOneWidget);
      expect(files.deleted, ['file-new-1']);
    });

    testWidgets('deletes a video after confirming', (tester) async {
      final log = <String>[];
      final repository = FakeClassVideoRepository(videos: _videos(), log: log);
      final files = FakeVideoFileRepository(log: log);
      await tester.pumpAtSize(
        _tutorScreen(repository: repository, files: files),
        TestScreenSizes.phone,
      );

      await _tap(
        tester,
        find.byKey(ClassVideosScreen.rowMenuKey('video-loops')),
      );
      await _tap(tester, find.text('삭제'));
      expect(find.text('영상을 삭제할까요?'), findsOneWidget);
      await _tap(tester, find.text('취소'));
      expect(log, isEmpty);

      await _tap(
        tester,
        find.byKey(ClassVideosScreen.rowMenuKey('video-loops')),
      );
      await _tap(tester, find.text('삭제'));
      await _tap(tester, find.widgetWithText(FilledButton, '삭제'));

      expect(find.text('영상을 삭제했어요.'), findsOneWidget);
      expect(find.text('3주차 반복문 강의'), findsNothing);
      expect(find.text('과제 풀이 짧은 안내'), findsOneWidget);
      // Off the class list first, then the file.
      expect(log, [
        'videos.delete:video-loops',
        'files.delete:file-of-video-loops',
      ]);
    });

    testWidgets(
      'a video leaves the list even when its file cannot be removed',
      (tester) async {
        final repository = FakeClassVideoRepository(videos: _videos());
        final files = FakeVideoFileRepository()..failDeletes = true;
        await tester.pumpAtSize(
          _tutorScreen(repository: repository, files: files),
          TestScreenSizes.phone,
        );

        await _tap(
          tester,
          find.byKey(ClassVideosScreen.rowMenuKey('video-intro')),
        );
        await _tap(tester, find.text('삭제'));
        await _tap(tester, find.widgetWithText(FilledButton, '삭제'));

        expect(find.text('영상을 삭제했어요.'), findsOneWidget);
        expect(find.text('과제 풀이 짧은 안내'), findsNothing);
      },
    );

    testWidgets('is told when deleting fails', (tester) async {
      final repository = FakeClassVideoRepository(videos: _videos());
      await tester.pumpAtSize(
        _tutorScreen(repository: repository),
        TestScreenSizes.phone,
      );
      repository.failWrites = true;

      await _tap(
        tester,
        find.byKey(ClassVideosScreen.rowMenuKey('video-intro')),
      );
      await _tap(tester, find.text('삭제'));
      await _tap(tester, find.widgetWithText(FilledButton, '삭제'));

      expect(find.text('영상을 삭제하지 못했어요. 잠시 후 다시 시도해주세요.'), findsOneWidget);
      expect(find.text('과제 풀이 짧은 안내'), findsOneWidget);
    });

    testWidgets('gets the tutor menu with 영상 in it', (tester) async {
      await tester.pumpAtSize(_tutorScreen(), TestScreenSizes.tablet);

      await tester.tap(find.byTooltip('클래스 메뉴'));
      await tester.pumpAndSettle();

      expect(find.text('새 노트 작성'), findsOneWidget);
      expect(find.text('영상'), findsNWidgets(2));
    });
  });

  testWidgets('a tutor of another class is a viewer here', (tester) async {
    await tester.pumpAtSize(
      _screen(
        user: const AuthUser(uid: 'tutor-2', email: 'other@example.com'),
        role: UserRole.tutor,
      ),
      TestScreenSizes.phone,
    );

    expect(find.text('3주차 반복문 강의'), findsOneWidget);
    expect(find.byKey(ClassVideosScreen.uploadKey), findsNothing);
    expect(
      find.byKey(ClassVideosScreen.rowMenuKey('video-loops')),
      findsNothing,
    );
  });
}
