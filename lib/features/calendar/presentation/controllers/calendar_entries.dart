import 'package:tutoring/features/calendar/domain/entities/calendar_entry.dart';
import 'package:tutoring/features/calendar/domain/entities/class_event.dart';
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
/// by kind, then whole-day entries before timed ones in time order, then
/// title.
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
      if (byKind != 0) return byKind;
      final byTime = _minuteOfDay(a.time).compareTo(_minuteOfDay(b.time));
      return byTime != 0 ? byTime : a.title.compareTo(b.title);
    });
  }
  return byDay;
}

/// -1 for a whole-day entry, so it sorts before every timed one.
int _minuteOfDay(DateTime? time) =>
    time == null ? -1 : time.hour * 60 + time.minute;

/// What the tutor scheduled for [studyClass]: one entry per event of that
/// class, on the day it starts.
List<CalendarEntry> classEventEntries(
  StudyClass studyClass,
  Iterable<ClassEvent> events,
) => [
  for (final event in events)
    if (event.classId == studyClass.id)
      CalendarEntry(
        kind: CalendarEntryKind.classEvent,
        day: dayOnly(event.startAt.toLocal()),
        title: event.title,
        classId: studyClass.id,
        className: studyClass.title,
        targetId: event.id,
        time: event.allDay ? null : event.startAt.toLocal(),
        note: event.memo.trim().isEmpty ? null : event.memo.trim(),
      ),
];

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
