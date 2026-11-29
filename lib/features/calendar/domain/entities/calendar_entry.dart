import 'package:tutoring/features/calendar/domain/entities/holiday.dart';

/// [date] without its time part, as local midnight. Only year, month and day
/// are read, so a UTC value keeps its calendar day instead of shifting by the
/// time zone offset.
DateTime dayOnly(DateTime date) => DateTime(date.year, date.month, date.day);

/// What a line in the calendar stands for. The order is the order within a
/// day: the holiday, what happens during the day, then what is due by its
/// end.
enum CalendarEntryKind { holiday, classEvent, quizDue }

/// One line of one day in the calendar.
class CalendarEntry {
  const CalendarEntry({
    required this.kind,
    required this.day,
    required this.title,
    this.classId,
    this.className,
    this.targetId,
    this.time,
    this.note,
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

  /// The class the entry comes from; null for holidays.
  final String? classId;
  final String? className;

  /// What opening the entry leads to: the quiz id for
  /// [CalendarEntryKind.quizDue], the event id for
  /// [CalendarEntryKind.classEvent].
  final String? targetId;

  /// When it starts, for an entry at a set time; null for a whole-day one.
  final DateTime? time;

  /// Extra text under the title (the memo of a class event).
  final String? note;

  /// Whether tapping the entry can open something.
  bool get canOpen => classId != null && targetId != null;
}
