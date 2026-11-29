import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tutoring/core/format/date_labels.dart';
import 'package:tutoring/features/auth/domain/entities/auth_user.dart';
import 'package:tutoring/features/auth/domain/entities/user_role.dart';
import 'package:tutoring/features/calendar/data/dtos/class_event_dto.dart';
import 'package:tutoring/features/calendar/domain/entities/calendar_entry.dart';
import 'package:tutoring/features/calendar/domain/entities/class_event.dart';
import 'package:tutoring/features/calendar/domain/entities/holiday.dart';
import 'package:tutoring/features/calendar/presentation/controllers/calendar_entries.dart';
import 'package:tutoring/features/calendar/presentation/screens/calendar_screen.dart';
import 'package:tutoring/features/calendar/presentation/widgets/calendar_day_list.dart';
import 'package:tutoring/features/calendar/presentation/widgets/calendar_month_view.dart';
import 'package:tutoring/features/calendar/presentation/widgets/class_event_sheet.dart';
import 'package:tutoring/features/home/presentation/controllers/home_summary.dart';

import 'helpers/fake_repositories.dart';
import 'helpers/screen_sizes.dart';

/// Friday 25 December 2026, 09:00. Selected by default, and a holiday.
final _now = DateTime(2026, 12, 25, 9);

List<Override> get _clock => [homeClockProvider.overrideWithValue(() => _now)];

final _christmas = DateTime(2026, 12, 25);

/// A session at 19:00 with a memo and a whole-day exam, both on Christmas,
/// plus a session three days later.
List<ClassEvent> _events() => [
  sampleEvent(
    id: 'event-evening',
    title: '3주차 스터디 모임',
    memo: '도서관 3층 세미나실',
    startAt: DateTime(2026, 12, 25, 19),
    allDay: false,
  ),
  sampleEvent(id: 'event-exam', title: '중간 점검', startAt: _christmas),
  sampleEvent(
    id: 'event-later',
    title: '4주차 스터디 모임',
    startAt: DateTime(2026, 12, 28),
  ),
];

CalendarEntry _line(String eventId) => CalendarEntry(
  kind: CalendarEntryKind.classEvent,
  day: _christmas,
  title: '',
  classId: 'class-1',
  targetId: eventId,
);

Widget _calendar({
  String? classId = 'class-1',
  AuthUser user = tutorUser,
  UserRole role = UserRole.tutor,
  FakeClassEventRepository? repository,
}) => buildSignedInApp(
  home: CalendarScreen(classId: classId),
  user: user,
  role: role,
  classEventRepository: repository ?? FakeClassEventRepository(events: _events()),
  extraOverrides: _clock,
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

Future<void> _openAddSheet(WidgetTester tester) =>
    _tap(tester, find.byKey(CalendarScreen.addEventKey));

void main() {
  test('timeLabel writes the 12-hour clock the Korean way', () {
    expect(timeLabel(DateTime(2026, 1, 1, 9, 5)), '오전 9:05');
    expect(timeLabel(DateTime(2026, 1, 1, 19)), '오후 7:00');
    expect(timeLabel(DateTime(2026, 1, 1, 12)), '오후 12:00');
    expect(timeLabel(DateTime(2026, 1, 1, 0, 30)), '오전 12:30');
  });

  group('class events on the calendar', () {
    final studyClass = sampleClass();

    test('an event becomes one entry on the day it starts', () {
      final entries = classEventEntries(studyClass, [
        ..._events(),
        sampleEvent(id: 'other', classId: 'class-2', startAt: _christmas),
      ]);
      expect(entries, hasLength(3));

      final evening = entries.firstWhere((e) => e.targetId == 'event-evening');
      expect(evening.kind, CalendarEntryKind.classEvent);
      expect(evening.day, _christmas);
      expect(evening.time, DateTime(2026, 12, 25, 19));
      expect(evening.note, '도서관 3층 세미나실');
      expect(evening.className, '파이썬 기초 스터디');

      final exam = entries.firstWhere((e) => e.targetId == 'event-exam');
      expect(exam.time, isNull);
      expect(exam.note, isNull);
    });

    test('a day lists the holiday, then events by time, then deadlines', () {
      final byDay = groupEntriesByDay([
        ...quizDueEntries(studyClass, [
          sampleQuiz(id: 'quiz-1', title: '가', dueAt: _christmas),
        ]),
        ...classEventEntries(studyClass, [
          sampleEvent(
            id: 'late',
            title: '가',
            startAt: DateTime(2026, 12, 25, 19),
            allDay: false,
          ),
          sampleEvent(
            id: 'early',
            title: '나',
            startAt: DateTime(2026, 12, 25, 9, 30),
            allDay: false,
          ),
          sampleEvent(id: 'whole-day', title: '다', startAt: _christmas),
        ]),
        CalendarEntry.fromHoliday(Holiday(date: _christmas, name: '크리스마스')),
      ]);

      expect(
        byDay[_christmas]!.map((entry) => entry.targetId ?? entry.title),
        ['크리스마스', 'whole-day', 'early', 'late', 'quiz-1'],
      );
    });

    test('the stored document carries every field the rules check', () {
      final dto = ClassEventDto.fromDomain(_events().first);
      expect(dto.toFirestore(), {
        'classId': 'class-1',
        'title': '3주차 스터디 모임',
        'memo': '도서관 3층 세미나실',
        'startAt': Timestamp.fromDate(DateTime(2026, 12, 25, 19)),
        'allDay': false,
        'createdBy': 'tutor-1',
        'createdAt': Timestamp.fromDate(testDate),
        'updatedAt': Timestamp.fromDate(testDate),
      });
      expect(dto.toDomain()!.startAt, DateTime(2026, 12, 25, 19));
    });

    test('a title is required', () {
      expect(ClassEvent.titleError('  '), isNotNull);
      expect(ClassEvent.titleError('모임'), isNull);
    });
  });

  group('viewing', () {
    testAtScreenSizes(
      'a student sees the class events but cannot change them',
      () => _calendar(user: tuteeUser, role: UserRole.tutee),
      sizes: TestScreenSizes.allWithNarrowTablet,
      verify: (tester, size) async {
        final mobile = size.width < 600;
        expect(find.text('3주차 스터디 모임'), findsOneWidget);
        expect(find.text('클래스 일정 · 오후 7:00'), findsOneWidget);
        expect(find.text('도서관 3층 세미나실'), findsOneWidget);
        expect(find.text('중간 점검'), findsOneWidget);
        // The legend, and the caption of the whole-day event.
        expect(find.text('클래스 일정'), findsNWidgets(2));
        // Wide cells: the holiday first, two events behind it; and the
        // session on the 28th.
        expect(
          find.text('크리스마스 +2'),
          mobile ? findsNothing : findsOneWidget,
        );
        expect(
          find.text('4주차 스터디 모임'),
          mobile ? findsNothing : findsOneWidget,
        );

        expect(find.byKey(CalendarScreen.addEventKey), findsNothing);
        await _tap(
          tester,
          find.byKey(CalendarDayList.entryKey(_line('event-evening'))),
        );
        expect(find.byType(ClassEventSheet), findsNothing);
      },
    );

    testWidgets('the all-classes calendar is read-only, also for the tutor', (
      tester,
    ) async {
      await tester.pumpAtSize(_calendar(classId: null), TestScreenSizes.tablet);

      expect(
        find.text('클래스 일정 · 오후 7:00 · 파이썬 기초 스터디'),
        findsOneWidget,
      );
      expect(find.byKey(CalendarScreen.addEventKey), findsNothing);
      await _tap(
        tester,
        find.byKey(CalendarDayList.entryKey(_line('event-evening'))),
      );
      expect(find.byType(ClassEventSheet), findsNothing);
    });
  });

  group('the class tutor', () {
    for (final size in TestScreenSizes.all) {
      testWidgets('adds a whole-day event · ${size.width.toInt()}', (
        tester,
      ) async {
        final repository = FakeClassEventRepository();
        await tester.pumpAtSize(_calendar(repository: repository), size);
        expect(find.text('일정 추가'), findsOneWidget);

        await _openAddSheet(tester);
        expect(tester.takeException(), isNull);
        expect(find.byType(ClassEventSheet), findsOneWidget);
        // The selected day is filled in.
        expect(
          find.descendant(
            of: find.byType(ClassEventSheet),
            matching: find.text('12월 25일 (금)'),
          ),
          findsOneWidget,
        );

        await tester.enterText(
          find.byKey(ClassEventSheet.titleFieldKey),
          '  기말 대비 모임  ',
        );
        await tester.enterText(
          find.byKey(ClassEventSheet.memoFieldKey),
          '온라인으로 진행',
        );
        await _tap(tester, find.byKey(ClassEventSheet.saveButtonKey));
        expect(tester.takeException(), isNull);

        expect(find.byType(ClassEventSheet), findsNothing);
        expect(find.text('일정을 저장했어요.'), findsOneWidget);
        expect(find.text('기말 대비 모임'), findsOneWidget);
        expect(find.text('온라인으로 진행'), findsOneWidget);

        final saved = repository.events.single;
        expect(saved.title, '기말 대비 모임');
        expect(saved.memo, '온라인으로 진행');
        expect(saved.startAt, _christmas);
        expect(saved.allDay, isTrue);
        expect(saved.classId, 'class-1');
        expect(saved.createdBy, tutorUser.uid);
        expect(saved.createdAt, _now);
      });
    }

    testWidgets('sets a start time; the picker speaks Korean', (tester) async {
      final repository = FakeClassEventRepository();
      await tester.pumpAtSize(
        _calendar(repository: repository),
        TestScreenSizes.phone,
      );
      await _openAddSheet(tester);

      expect(find.byKey(ClassEventSheet.timeFieldKey), findsNothing);
      await _tap(tester, find.byKey(ClassEventSheet.timeSwitchKey));
      // The next full hour after 09:00.
      expect(find.text('오전 10:00'), findsOneWidget);

      await _tap(tester, find.byKey(ClassEventSheet.timeFieldKey));
      expect(find.text('시작 시간 선택'), findsOneWidget);
      await tester.tap(find.text('확인'));
      await _settle(tester);
      expect(find.text('오전 10:00'), findsOneWidget);

      await tester.enterText(find.byKey(ClassEventSheet.titleFieldKey), '모임');
      await _tap(tester, find.byKey(ClassEventSheet.saveButtonKey));

      final saved = repository.events.single;
      expect(saved.allDay, isFalse);
      expect(saved.startAt, DateTime(2026, 12, 25, 10));
      expect(find.text('클래스 일정 · 오전 10:00'), findsOneWidget);
    });

    testWidgets('picks another day and the calendar follows it', (
      tester,
    ) async {
      final repository = FakeClassEventRepository();
      await tester.pumpAtSize(
        _calendar(repository: repository),
        TestScreenSizes.tablet,
      );
      await _openAddSheet(tester);

      await _tap(tester, find.byKey(ClassEventSheet.dateFieldKey));
      expect(find.text('날짜 선택'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(DatePickerDialog),
          matching: find.text('28'),
        ),
      );
      await _settle(tester);
      await tester.tap(find.text('확인'));
      await _settle(tester);

      await tester.enterText(find.byKey(ClassEventSheet.titleFieldKey), '보충');
      await _tap(tester, find.byKey(ClassEventSheet.saveButtonKey));

      expect(repository.events.single.startAt, DateTime(2026, 12, 28));
      // The calendar now shows the 28th with the new event.
      expect(find.text('12월 28일 (월)'), findsOneWidget);
      expect(find.text('보충'), findsNWidgets(2));
    });

    testWidgets('needs a title, and a failed save keeps the form open', (
      tester,
    ) async {
      final repository = FakeClassEventRepository(failWrites: true);
      await tester.pumpAtSize(
        _calendar(repository: repository),
        TestScreenSizes.phone,
      );
      await _openAddSheet(tester);

      await _tap(tester, find.byKey(ClassEventSheet.saveButtonKey));
      expect(find.text('일정 제목을 입력해주세요.'), findsOneWidget);

      await tester.enterText(find.byKey(ClassEventSheet.titleFieldKey), '모임');
      await _tap(tester, find.byKey(ClassEventSheet.saveButtonKey));
      expect(find.textContaining('저장하지 못했어요'), findsOneWidget);
      expect(find.byType(ClassEventSheet), findsOneWidget);
      expect(repository.events, isEmpty);

      repository.failWrites = false;
      await _tap(tester, find.byKey(ClassEventSheet.saveButtonKey));
      expect(find.byType(ClassEventSheet), findsNothing);
      expect(repository.events.single.title, '모임');
    });

    testWidgets('edits an event from its line', (tester) async {
      final repository = FakeClassEventRepository(events: _events());
      await tester.pumpAtSize(
        _calendar(repository: repository),
        TestScreenSizes.desktop,
      );

      await _tap(
        tester,
        find.byKey(CalendarDayList.entryKey(_line('event-evening'))),
      );
      expect(find.text('일정 수정'), findsOneWidget);
      expect(find.text('오후 7:00'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(ClassEventSheet.titleFieldKey))
            .controller!
            .text,
        '3주차 스터디 모임',
      );

      await tester.enterText(
        find.byKey(ClassEventSheet.titleFieldKey),
        '3주차 모임 (장소 변경)',
      );
      await _tap(tester, find.byKey(ClassEventSheet.saveButtonKey));

      expect(repository.events, hasLength(3));
      final edited = repository.events.firstWhere(
        (event) => event.id == 'event-evening',
      );
      expect(edited.title, '3주차 모임 (장소 변경)');
      expect(edited.startAt, DateTime(2026, 12, 25, 19));
      expect(edited.allDay, isFalse);
      // The original author and creation time stay; only the update moves.
      expect(edited.createdAt, testDate);
      expect(edited.updatedAt, _now);
      expect(find.text('3주차 모임 (장소 변경)'), findsOneWidget);
    });

    testWidgets('deletes an event after confirming', (tester) async {
      final repository = FakeClassEventRepository(events: _events());
      await tester.pumpAtSize(
        _calendar(repository: repository),
        TestScreenSizes.phone,
      );

      await _tap(
        tester,
        find.byKey(CalendarDayList.entryKey(_line('event-exam'))),
      );
      await _tap(tester, find.byKey(ClassEventSheet.deleteButtonKey));
      expect(find.text('일정을 삭제할까요?'), findsOneWidget);

      // Backing out of the question keeps the event and the form.
      await tester.tap(find.text('취소'));
      await _settle(tester);
      expect(find.byType(ClassEventSheet), findsOneWidget);
      expect(repository.events, hasLength(3));

      await _tap(tester, find.byKey(ClassEventSheet.deleteButtonKey));
      await tester.tap(find.widgetWithText(FilledButton, '삭제'));
      await _settle(tester);

      expect(find.byType(ClassEventSheet), findsNothing);
      expect(find.text('일정을 삭제했어요.'), findsOneWidget);
      expect(find.text('중간 점검'), findsNothing);
      expect(repository.events.map((event) => event.id), [
        'event-evening',
        'event-later',
      ]);
    });

    testWidgets('a new event has no delete button', (tester) async {
      await tester.pumpAtSize(_calendar(), TestScreenSizes.phone);
      await _openAddSheet(tester);
      expect(find.byKey(ClassEventSheet.deleteButtonKey), findsNothing);
      expect(find.text('일정 추가'), findsNWidgets(3));

      await tester.tap(find.byTooltip('닫기'));
      await _settle(tester);
      expect(find.byType(ClassEventSheet), findsNothing);
      // The day cell of the 28th still carries its event.
      await tester.tap(
        find.byKey(CalendarMonthView.dayKey(DateTime(2026, 12, 28))),
      );
      await _settle(tester);
      expect(find.text('4주차 스터디 모임'), findsOneWidget);
    });
  });
}
