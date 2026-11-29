import 'package:tutoring/features/calendar/domain/entities/calendar_entry.dart';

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

const _weekdayLabels = ['월', '화', '수', '목', '금', '토', '일'];

/// "일" … "토" for [weekday] (`DateTime.monday` … `DateTime.sunday`).
String weekdayLabel(int weekday) => _weekdayLabels[weekday - 1];

/// "2026년 12월".
String monthTitle(DateTime month) => '${month.year}년 ${month.month}월';

/// "12월 25일 (금)".
String dayTitle(DateTime day) =>
    '${day.month}월 ${day.day}일 (${weekdayLabel(day.weekday)})';
