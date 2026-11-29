import 'package:tutoring/features/calendar/domain/entities/calendar_entry.dart';
import 'package:tutoring/features/classes/domain/entities/study_class.dart';
import 'package:tutoring/features/quizzes/domain/entities/quiz_status.dart';
import 'package:tutoring/features/quizzes/domain/entities/study_quiz.dart';

/// First and last day of the six-week grid that shows the month of [month].
/// Weeks start on Sunday, so the grid may begin in the month before and end
/// in the month after.
({DateTime start, DateTime end}) visibleRange(DateTime month) {
  final first = DateTime(month.year, month.month);
  final start = DateTime(first.year, first.month, 1 - first.weekday % 7);
  return (
    start: start,
    end: DateTime(start.year, start.month, start.day + 41),
  );
}

/// Years the grid of [month] touches: one, or two around the new year.
Set<int> visibleYears(DateTime month) {
  final range = visibleRange(month);
  return {range.start.year, range.end.year};
}

/// Entries by day (keys are `dayOnly` values); within a day they are ordered
/// by kind, then title.
Map<DateTime, List<CalendarEntry>> groupEntriesByDay(
  Iterable<CalendarEntry> entries,
) {
  final byDay = <DateTime, List<CalendarEntry>>{};
  for (final entry in entries) {
    byDay.putIfAbsent(dayOnly(entry.day), () => []).add(entry);
  }
  for (final list in byDay.values) {
    list.sort((a, b) {
      final byKind = a.kind.index.compareTo(b.kind.index);
      return byKind != 0 ? byKind : a.title.compareTo(b.title);
    });
  }
  return byDay;
}

/// Deadlines of [studyClass]: one entry per published quiz of that class
/// that has a due date, on the due day.
List<CalendarEntry> quizDueEntries(
  StudyClass studyClass,
  Iterable<StudyQuiz> quizzes,
) => [
  for (final quiz in quizzes)
    if (quiz.dueAt case final dueAt?
        when quiz.classId == studyClass.id &&
            quiz.status == QuizStatus.published)
      CalendarEntry(
        kind: CalendarEntryKind.quizDue,
        day: dayOnly(dueAt.toLocal()),
        title: quiz.title,
        classId: studyClass.id,
        className: studyClass.title,
        targetId: quiz.id,
      ),
];
