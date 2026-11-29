import 'package:flutter_test/flutter_test.dart';
import 'package:tutoring/core/format/date_labels.dart';
import 'package:tutoring/features/calendar/domain/entities/calendar_entry.dart';
import 'package:tutoring/features/calendar/domain/entities/holiday.dart';
import 'package:tutoring/features/calendar/presentation/controllers/calendar_entries.dart';
import 'package:tutoring/features/quizzes/domain/entities/quiz_status.dart';

import 'helpers/fake_repositories.dart';

void main() {
  test('dayOnly keeps the calendar day of local and UTC values', () {
    expect(dayOnly(DateTime(2026, 12, 25, 23, 59)), DateTime(2026, 12, 25));
    // The month grid hands out UTC midnights; the day must not shift.
    expect(dayOnly(DateTime.utc(2026, 12, 25)), DateTime(2026, 12, 25));
    expect(dayOnly(DateTime.utc(2026, 12, 25)).isUtc, isFalse);
  });

  group('visibleRange', () {
    test('starts on the Sunday on or before the 1st and spans six weeks', () {
      // 1 December 2026 is a Tuesday.
      final december = visibleRange(DateTime(2026, 12, 25));
      expect(december.start, DateTime(2026, 11, 29));
      expect(december.end, DateTime(2027, 1, 9));

      // 1 November 2026 is a Sunday: the grid starts on the 1st itself.
      final november = visibleRange(DateTime(2026, 11, 7));
      expect(november.start, DateTime(2026, 11, 1));
      expect(november.end, DateTime(2026, 12, 12));
    });

    test('the years it touches', () {
      expect(visibleYears(DateTime(2026, 6, 15)), {2026});
      expect(visibleYears(DateTime(2026, 12, 25)), {2026, 2027});
      // 1 January 2027 is a Friday, so the grid opens in December 2026.
      expect(visibleYears(DateTime(2027, 1, 1)), {2026, 2027});
    });
  });

  test('groupEntriesByDay keys by day and orders each day by title', () {
    final christmas = DateTime(2026, 12, 25);
    final byDay = groupEntriesByDay([
      CalendarEntry(
        kind: CalendarEntryKind.holiday,
        day: DateTime(2026, 12, 25, 18),
        title: '크리스마스',
      ),
      CalendarEntry.fromHoliday(
        Holiday(date: christmas, name: '가나다'),
      ),
      CalendarEntry.fromHoliday(
        Holiday(date: DateTime(2027, 1, 1), name: '새해'),
      ),
    ]);

    expect(byDay.keys, {christmas, DateTime(2027, 1, 1)});
    expect(byDay[christmas]!.map((entry) => entry.title), ['가나다', '크리스마스']);
    expect(byDay[DateTime(2026, 12, 24)], isNull);
  });

  group('quizDueEntries', () {
    final studyClass = sampleClass();

    test('one entry per published quiz of the class with a deadline', () {
      final entries = quizDueEntries(studyClass, [
        sampleQuiz(
          id: 'quiz-1',
          title: '3주차 확인 퀴즈',
          dueAt: DateTime(2026, 12, 28, 23, 59, 59),
        ),
        sampleQuiz(id: 'quiz-2'),
        sampleQuiz(
          id: 'quiz-3',
          status: QuizStatus.draft,
          dueAt: DateTime(2026, 12, 28, 23, 59, 59),
        ),
        sampleQuiz(
          id: 'quiz-4',
          classId: 'class-2',
          dueAt: DateTime(2026, 12, 28, 23, 59, 59),
        ),
      ]);

      expect(entries, hasLength(1));
      final entry = entries.single;
      expect(entry.kind, CalendarEntryKind.quizDue);
      expect(entry.day, DateTime(2026, 12, 28));
      expect(entry.title, '3주차 확인 퀴즈');
      expect(entry.classId, 'class-1');
      expect(entry.className, '파이썬 기초 스터디');
      expect(entry.targetId, 'quiz-1');
      expect(entry.canOpen, isTrue);
    });

    test('a deadline stored in UTC lands on the local day', () {
      final dueAt = DateTime(2026, 12, 28, 23, 59, 59).toUtc();
      final entry = quizDueEntries(studyClass, [
        sampleQuiz(id: 'quiz-1', dueAt: dueAt),
      ]).single;
      expect(entry.day, DateTime(2026, 12, 28));
    });

    test('holidays come before quizzes on the same day', () {
      final day = DateTime(2026, 12, 25);
      final byDay = groupEntriesByDay([
        ...quizDueEntries(studyClass, [
          sampleQuiz(id: 'quiz-1', title: '가', dueAt: day),
        ]),
        CalendarEntry.fromHoliday(Holiday(date: day, name: '크리스마스')),
      ]);
      expect(byDay[day]!.map((entry) => entry.kind), [
        CalendarEntryKind.holiday,
        CalendarEntryKind.quizDue,
      ]);
      expect(byDay[day]!.first.canOpen, isFalse);
    });
  });

  test('titles are written the Korean way', () {
    expect(monthTitle(DateTime(2026, 12, 25)), '2026년 12월');
    expect(dayTitle(DateTime(2026, 12, 25)), '12월 25일 (금)');
    expect(dayTitle(DateTime(2026, 11, 1)), '11월 1일 (일)');
    expect(weekdayLabel(DateTime.monday), '월');
    expect(weekdayLabel(DateTime.sunday), '일');
  });
}
