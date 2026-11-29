import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:tutoring/core/router/app_routes.dart';
import 'package:tutoring/features/auth/domain/entities/auth_user.dart';
import 'package:tutoring/features/auth/domain/entities/user_role.dart';
import 'package:tutoring/features/calendar/presentation/screens/calendar_screen.dart';
import 'package:tutoring/features/calendar/presentation/widgets/calendar_month_view.dart';
import 'package:tutoring/features/home/presentation/controllers/home_summary.dart';
import 'package:tutoring/features/home/presentation/home_screen.dart';

import 'helpers/fake_repositories.dart';
import 'helpers/screen_sizes.dart';

/// Christmas morning 2026: a Friday, a public holiday, and a month whose
/// grid reaches into January 2027.
final _christmas = DateTime(2026, 12, 25, 9);

List<Override> _clock([DateTime? now]) => [
  homeClockProvider.overrideWithValue(() => now ?? _christmas),
];

Widget _calendar({
  String? classId,
  AuthUser user = tuteeUser,
  UserRole role = UserRole.tutee,
  FakeHolidayRepository? holidays,
}) => buildSignedInApp(
  home: CalendarScreen(classId: classId),
  user: user,
  role: role,
  holidayRepository: holidays,
  extraOverrides: _clock(),
);

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapDay(WidgetTester tester, DateTime day) async {
  await tester.tap(find.byKey(CalendarMonthView.dayKey(day)));
  await _settle(tester);
}

void main() {
  testAtScreenSizes(
    'calendar tab shows the month, the holidays and today',
    _calendar,
    sizes: TestScreenSizes.allWithNarrowTablet,
    verify: (tester, size) async {
      final desktop = size.width >= 1200;
      final mobile = size.width < 600;

      expect(find.text('2026년 12월'), findsOneWidget);
      expect(find.text('일'), findsOneWidget);
      expect(find.text('토'), findsOneWidget);

      // Today is selected, so its entries are listed under the grid.
      expect(find.text('12월 25일 (금)'), findsOneWidget);
      expect(find.text('공휴일'), findsOneWidget);
      // The 오늘 button of the month header and the chip next to the day.
      expect(find.text('오늘'), findsNWidgets(2));
      // Tablet and desktop also write the holiday inside its cell; 새해 is
      // the 1 January cell of the following month.
      expect(find.text('크리스마스'), findsNWidgets(mobile ? 1 : 2));
      expect(find.text('새해'), mobile ? findsNothing : findsOneWidget);

      expect(find.textContaining('Nager.Date'), findsOneWidget);
      // The top bar title, plus the bottom tab below desktop.
      expect(find.text('캘린더'), findsNWidgets(desktop ? 1 : 2));
      expect(find.text('홈'), desktop ? findsNothing : findsOneWidget);
    },
  );

  testWidgets('tapping a day lists it, 오늘 comes back', (tester) async {
    await tester.pumpAtSize(_calendar(), TestScreenSizes.phone);

    await _tapDay(tester, DateTime(2026, 12, 24));
    expect(find.text('12월 24일 (목)'), findsOneWidget);
    expect(find.text('이 날은 일정이 없어요.'), findsOneWidget);
    expect(find.text('크리스마스'), findsNothing);
    // Only the button is left; the chip belongs to today.
    expect(find.text('오늘'), findsOneWidget);

    await tester.tap(find.byKey(CalendarMonthView.todayButtonKey));
    await _settle(tester);
    expect(find.text('12월 25일 (금)'), findsOneWidget);
    expect(find.text('크리스마스'), findsOneWidget);
  });

  testWidgets('the arrows change the month and each year loads once', (
    tester,
  ) async {
    final holidays = FakeHolidayRepository();
    await tester.pumpAtSize(
      _calendar(holidays: holidays),
      TestScreenSizes.tablet,
    );

    await tester.tap(find.byTooltip(CalendarMonthView.nextMonthTooltip));
    await _settle(tester);
    expect(find.text('2027년 1월'), findsOneWidget);
    // The selected day did not move with the page.
    expect(find.text('12월 25일 (금)'), findsOneWidget);

    await _tapDay(tester, DateTime(2027, 1, 1));
    expect(find.text('1월 1일 (금)'), findsOneWidget);
    expect(find.text('새해'), findsNWidgets(2));

    await tester.tap(find.byTooltip(CalendarMonthView.previousMonthTooltip));
    await _settle(tester);
    await tester.tap(find.byTooltip(CalendarMonthView.previousMonthTooltip));
    await _settle(tester);
    expect(find.text('2026년 11월'), findsOneWidget);

    expect(holidays.requestedYears..sort(), [2026, 2027]);
  });

  testWidgets('a failed holiday request leaves the calendar usable', (
    tester,
  ) async {
    final holidays = FakeHolidayRepository(fail: true);
    await tester.pumpAtSize(
      _calendar(holidays: holidays),
      TestScreenSizes.phone,
    );

    expect(find.text('공휴일 정보를 불러오지 못했어요.'), findsOneWidget);
    expect(find.text('2026년 12월'), findsOneWidget);
    expect(find.text('이 날은 일정이 없어요.'), findsOneWidget);

    holidays.fail = false;
    await tester.tap(find.byKey(CalendarScreen.holidayRetryKey));
    await _settle(tester);

    expect(find.text('공휴일 정보를 불러오지 못했어요.'), findsNothing);
    expect(find.text('크리스마스'), findsOneWidget);
  });

  testAtScreenSizes(
    'class calendar carries the class menu instead of the tabs',
    () => _calendar(classId: 'class-1'),
    sizes: TestScreenSizes.allWithNarrowTablet,
    verify: (tester, size) async {
      expect(find.text('파이썬 기초 스터디'), findsOneWidget);
      expect(find.text('일정'), findsOneWidget);
      expect(find.text('2026년 12월'), findsOneWidget);
      expect(find.text('캘린더'), findsNothing);
      expect(find.text('마이'), findsNothing);

      final desktop = size.width >= 1200;
      await tester.tap(find.byTooltip(desktop ? '메뉴 열기' : '클래스 메뉴'));
      await tester.pumpAndSettle();
      // The page heading and the highlighted menu entry.
      expect(find.text('일정'), findsNWidgets(2));
      expect(find.text('복습'), findsOneWidget);
    },
  );

  testWidgets('the tutor of the class gets the tutor menu', (tester) async {
    await tester.pumpAtSize(
      _calendar(classId: 'class-1', user: tutorUser, role: UserRole.tutor),
      TestScreenSizes.tablet,
    );

    await tester.tap(find.byTooltip('클래스 메뉴'));
    await tester.pumpAndSettle();

    expect(find.text('새 노트 작성'), findsOneWidget);
    expect(find.text('일정'), findsNWidgets(2));
    expect(find.text('복습'), findsNothing);
  });

  group('entry points', () {
    GoRouter router() => GoRouter(
      initialLocation: AppRoutes.home,
      routes: [
        GoRoute(path: AppRoutes.home, builder: (_, _) => const HomeScreen()),
        GoRoute(
          path: AppRoutes.calendar,
          builder: (_, _) => const CalendarScreen(),
        ),
      ],
    );

    Widget app() => buildSignedInApp(
      router: router(),
      user: tuteeUser,
      extraOverrides: _clock(),
    );

    testWidgets('the 캘린더 tab opens it and 홈 leads back', (tester) async {
      await tester.pumpAtSize(app(), TestScreenSizes.phone);

      await tester.tap(find.text('캘린더'));
      await _settle(tester);
      expect(find.byType(CalendarScreen), findsOneWidget);
      expect(find.text('2026년 12월'), findsOneWidget);

      await tester.tap(find.text('홈'));
      await _settle(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('desktop opens it from the home header', (tester) async {
      await tester.pumpAtSize(app(), TestScreenSizes.desktop);
      expect(find.text('캘린더'), findsNothing);

      await tester.tap(find.byTooltip('캘린더'));
      await _settle(tester);
      expect(find.byType(CalendarScreen), findsOneWidget);

      await tester.tap(find.byTooltip('홈으로'));
      await _settle(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
    });
  });
}
