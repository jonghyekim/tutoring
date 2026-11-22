import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:tutoring/core/router/app_routes.dart';
import 'package:tutoring/features/classes/domain/entities/study_class.dart';
import 'package:tutoring/features/classes/presentation/screens/discover_classes_screen.dart';
import 'package:tutoring/features/classes/presentation/widgets/class_add_sheet.dart';

import 'helpers/fake_repositories.dart';
import 'helpers/screen_sizes.dart';

class _Stub extends StatelessWidget {
  const _Stub(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Scaffold(body: Center(child: Text(text)));
}

List<StudyClass> _catalog() => [
  sampleClass(
    id: 'class-1',
    title: '파이썬 기초 스터디',
    category: '프로그래밍',
    tutorName: '김튜터',
    inviteCode: 'CODE-PY01',
    memberCount: 5,
    createdAt: testDate.add(const Duration(days: 1)),
  ),
  sampleClass(
    id: 'class-2',
    title: '토익 스피킹 집중반',
    category: '어학',
    description: '매일 20분 실전 답변 연습해요.',
    tutorName: '박영어',
    inviteCode: 'CODE-EN02',
    memberCount: 12,
    createdAt: testDate.add(const Duration(days: 3)),
  ),
  sampleClass(
    id: 'class-3',
    title: 'UI/UX 피그마 스터디',
    category: '디자인',
    description: '컴포넌트 시스템 함께 만들기',
    tutorName: '이디자인',
    inviteCode: 'CODE-UX03',
    memberCount: 8,
    createdAt: testDate.add(const Duration(days: 2)),
  ),
  sampleClass(
    id: 'class-4',
    title: '레거시 자유 스터디',
    category: 'STUDY',
    description: '이전 버전에서 만든 클래스',
    tutorName: '최자유',
    inviteCode: 'CODE-LG04',
    memberCount: 3,
    createdAt: testDate,
  ),
];

GoRouter _router() => GoRouter(
  initialLocation: AppRoutes.discover,
  routes: [
    GoRoute(
      path: AppRoutes.discover,
      builder: (_, _) => const DiscoverClassesScreen(),
    ),
    GoRoute(
      path: AppRoutes.classPath,
      builder: (_, state) => _Stub('class ${state.pathParameters['classId']}'),
    ),
    GoRoute(path: AppRoutes.home, builder: (_, _) => const _Stub('home')),
  ],
);

Widget _app({List<String>? log}) => buildSignedInApp(
  router: _router(),
  user: tuteeUser,
  classes: [_catalog().first],
  allClasses: _catalog(),
  log: log,
);

void main() {
  test('StudyClassCategories.matches groups legacy categories under 기타', () {
    expect(StudyClassCategories.matches('프로그래밍', '전체'), isTrue);
    expect(StudyClassCategories.matches('프로그래밍', '프로그래밍'), isTrue);
    expect(StudyClassCategories.matches('프로그래밍', '어학'), isFalse);
    expect(StudyClassCategories.matches('STUDY', '전체'), isTrue);
    expect(StudyClassCategories.matches('STUDY', '기타'), isTrue);
    expect(StudyClassCategories.matches('기타', '기타'), isTrue);
  });

  test('filterDiscoverClasses filters by category, query, joinable and sort', () {
    final catalog = _catalog();
    final joined = {'class-1'};

    final byCategory = filterDiscoverClasses(
      catalog,
      category: '어학',
      query: '',
      sort: DiscoverClassSort.latest,
      onlyJoinable: false,
      joinedClassIds: joined,
    );
    expect(byCategory.map((c) => c.id), ['class-2']);

    final popularJoinable = filterDiscoverClasses(
      catalog,
      category: '전체',
      query: '',
      sort: DiscoverClassSort.popular,
      onlyJoinable: true,
      joinedClassIds: joined,
    );
    expect(popularJoinable.map((c) => c.id), ['class-2', 'class-3', 'class-4']);

    final searched = filterDiscoverClasses(
      catalog,
      category: '전체',
      query: '피그마',
      sort: DiscoverClassSort.latest,
      onlyJoinable: false,
      joinedClassIds: joined,
    );
    expect(searched.map((c) => c.id), ['class-3']);
  });

  for (final size in TestScreenSizes.all) {
    testWidgets('discover screen fits and filters at ${size.width.toInt()}', (
      tester,
    ) async {
      await tester.pumpAtSize(_app(), size);
      expect(find.text('총 4개의 스터디'), findsOneWidget);
      expect(find.text('파이썬 기초 스터디'), findsOneWidget);
      expect(find.text('토익 스피킹 집중반'), findsOneWidget);

      await tester.tap(find.byKey(DiscoverClassesScreen.categoryChipKey('어학')));
      await tester.pumpAndSettle();
      expect(find.text('총 1개의 스터디'), findsOneWidget);
      expect(find.text('토익 스피킹 집중반'), findsOneWidget);
      expect(find.text('파이썬 기초 스터디'), findsNothing);

      await tester.tap(find.byKey(DiscoverClassesScreen.categoryChipKey('기타')));
      await tester.pumpAndSettle();
      expect(find.text('레거시 자유 스터디'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('joining a discovered class joins and opens it', (tester) async {
    final log = <String>[];
    await tester.pumpAtSize(_app(log: log), TestScreenSizes.desktop);

    await tester.tap(find.byKey(DiscoverClassesScreen.categoryChipKey('어학')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('스터디 참여하기'));
    await tester.pumpAndSettle();

    expect(log, contains('classes.join:class-2'));
    expect(find.text('class class-2'), findsOneWidget);
  });

  testWidgets('class creation sheet lets the user pick a category', (
    tester,
  ) async {
    final log = <String>[];
    await tester.pumpAtSize(
      buildSignedInApp(
        user: tutorUser,
        log: log,
        home: Scaffold(
          body: Builder(
            builder:
                (context) => FilledButton(
                  onPressed: () => showClassAddSheet(context),
                  child: const Text('열기'),
                ),
          ),
        ),
      ),
      TestScreenSizes.desktop,
    );

    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '영어 회화 스터디');
    await tester.tap(find.text('어학'));
    await tester.pump();
    await tester.tap(find.text('클래스 만들기'));
    await tester.pumpAndSettle();

    expect(log, contains('classes.create:영어 회화 스터디:어학'));
    expect(find.textContaining('참여 코드:'), findsOneWidget);
  });
}
