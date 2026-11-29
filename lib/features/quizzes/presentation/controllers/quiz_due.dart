import 'package:tutoring/core/format/date_labels.dart';

/// The last second of [day]. A quiz due "on" a day stays open through it, so
/// a deadline is stored as this moment.
DateTime endOfDay(DateTime day) =>
    DateTime(day.year, day.month, day.day, 23, 59, 59);

/// Whole calendar days from the day of [now] to the due day: 0 on the due
/// day itself, negative once it has passed.
int daysUntilDue(DateTime dueAt, DateTime now) {
  final due = dueAt.toLocal();
  final today = now.toLocal();
  // Counted between UTC midnights so a daylight-saving change cannot make a
  // day 23 or 25 hours long.
  return DateTime.utc(due.year, due.month, due.day)
      .difference(DateTime.utc(today.year, today.month, today.day))
      .inDays;
}

/// "12월 25일 (금) 마감".
String dueDateLabel(DateTime dueAt) => '${dayTitle(dueAt.toLocal())} 마감';

/// How close the deadline is, seen from [now]: "D-3", "오늘 마감" or
/// "마감 지남".
String dueCountdownLabel(DateTime dueAt, DateTime now) {
  final days = daysUntilDue(dueAt, now);
  if (days > 0) return 'D-$days';
  return days == 0 ? '오늘 마감' : '마감 지남';
}
