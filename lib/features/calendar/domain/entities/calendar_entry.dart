import 'package:tutoring/features/calendar/domain/entities/holiday.dart';

/// [date] without its time part, as local midnight. Only year, month and day
/// are read, so a UTC value keeps its calendar day instead of shifting by the
/// time zone offset.
DateTime dayOnly(DateTime date) => DateTime(date.year, date.month, date.day);

/// What a line in the calendar stands for.
enum CalendarEntryKind { holiday }

/// One line of one day in the calendar.
class CalendarEntry {
  const CalendarEntry({
    required this.kind,
    required this.day,
    required this.title,
  });

  factory CalendarEntry.fromHoliday(Holiday holiday) => CalendarEntry(
    kind: CalendarEntryKind.holiday,
    day: dayOnly(holiday.date),
    title: holiday.name,
  );

  final CalendarEntryKind kind;

  /// The day the entry belongs to, normalized with [dayOnly].
  final DateTime day;
  final String title;
}
