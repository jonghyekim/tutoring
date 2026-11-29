import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:tutoring/core/format/date_labels.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/core/theme/app_tokens.dart';
import 'package:tutoring/features/calendar/domain/entities/calendar_entry.dart';
import 'package:tutoring/features/calendar/presentation/widgets/calendar_entry_style.dart';

/// Month grid (table_calendar) under a title row with 오늘 and the previous /
/// next month buttons. Sundays and holidays are red; a day with entries shows
/// a dot per kind of entry on mobile and the first entry's title on tablet and
/// desktop.
class CalendarMonthView extends StatefulWidget {
  const CalendarMonthView({
    super.key,
    required this.focusedDay,
    required this.selectedDay,
    required this.today,
    required this.entriesByDay,
    required this.onDaySelected,
    required this.onMonthChanged,
  });

  /// Any day of the month on show.
  final DateTime focusedDay;
  final DateTime selectedDay;
  final DateTime today;

  /// Entries keyed by `dayOnly` days.
  final Map<DateTime, List<CalendarEntry>> entriesByDay;

  /// A day was tapped, or 오늘 was pressed.
  final void Function(DateTime selectedDay, DateTime focusedDay) onDaySelected;

  /// The month on show changed (swipe or the arrow buttons).
  final ValueChanged<DateTime> onMonthChanged;

  static const todayButtonKey = Key('calendar-today-button');
  static const previousMonthTooltip = '이전 달';
  static const nextMonthTooltip = '다음 달';

  /// Key of the cell for [day]; tests tap it.
  static Key dayKey(DateTime day) =>
      Key('calendar-day-${day.year}-${day.month}-${day.day}');

  @override
  State<CalendarMonthView> createState() => _CalendarMonthViewState();
}

class _CalendarMonthViewState extends State<CalendarMonthView> {
  static const _locale = 'ko_KR';

  /// How many years before and after today can be opened.
  static const _yearsAround = 5;

  @override
  void initState() {
    super.initState();
    // table_calendar reads Korean day names for its screen-reader labels.
    // This variant loads the names bundled with the app and finishes before
    // it returns, so the first frame can already use them.
    unawaited(initializeDateFormatting(_locale));
  }

  @override
  Widget build(BuildContext context) {
    final wide = context.screenType != ScreenType.mobile;
    final focused = widget.focusedDay;
    final firstDay = DateTime(widget.today.year - _yearsAround);
    final lastDay = DateTime(widget.today.year + _yearsAround, 12, 31);
    final previous = DateTime(focused.year, focused.month - 1);
    final next = DateTime(focused.year, focused.month + 1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _MonthHeader(
          title: monthTitle(focused),
          onToday: () => widget.onDaySelected(widget.today, widget.today),
          onPrevious:
              previous.isBefore(firstDay)
                  ? null
                  : () => widget.onMonthChanged(previous),
          onNext:
              next.isAfter(lastDay) ? null : () => widget.onMonthChanged(next),
        ),
        const SizedBox(height: AppSpacing.xs),
        TableCalendar<CalendarEntry>(
          locale: _locale,
          firstDay: firstDay,
          lastDay: lastDay,
          focusedDay: focused,
          currentDay: widget.today,
          headerVisible: false,
          sixWeekMonthsEnforced: true,
          availableGestures: AvailableGestures.horizontalSwipe,
          availableCalendarFormats: const {CalendarFormat.month: '월'},
          rowHeight: wide ? 68 : 56,
          daysOfWeekHeight: 32,
          selectedDayPredicate: (day) => isSameDay(day, widget.selectedDay),
          onDaySelected:
              (selected, focused) =>
                  widget.onDaySelected(dayOnly(selected), dayOnly(focused)),
          onPageChanged: (focused) => widget.onMonthChanged(dayOnly(focused)),
          calendarBuilders: CalendarBuilders(
            dowBuilder:
                (context, day) => Center(
                  child: ExcludeSemantics(
                    child: Text(
                      weekdayLabel(day.weekday),
                      style: TextStyle(
                        color:
                            day.weekday == DateTime.sunday
                                ? AppColors.holiday
                                : AppColors.homeMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            prioritizedBuilder:
                (context, day, focusedDay) => _DayCell(
                  key: CalendarMonthView.dayKey(day),
                  day: day,
                  selected: isSameDay(day, widget.selectedDay),
                  today: isSameDay(day, widget.today),
                  outside: day.month != focusedDay.month,
                  entries: widget.entriesByDay[dayOnly(day)] ?? const [],
                  wide: wide,
                ),
          ),
        ),
      ],
    );
  }
}

class _MonthHeader extends StatelessWidget {
  const _MonthHeader({
    required this.title,
    required this.onToday,
    required this.onPrevious,
    required this.onNext,
  });

  final String title;
  final VoidCallback onToday;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const SizedBox(width: AppSpacing.xs),
      Expanded(
        child: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.homeInk,
            fontSize: 20,
            fontWeight: FontWeight.w800,
            letterSpacing: -.4,
          ),
        ),
      ),
      TextButton(
        key: CalendarMonthView.todayButtonKey,
        onPressed: onToday,
        style: TextButton.styleFrom(
          foregroundColor: AppColors.homeBrown,
          minimumSize: const Size(56, AppLayout.minTouchHeight),
        ),
        child: const Text(
          '오늘',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ),
      IconButton(
        tooltip: CalendarMonthView.previousMonthTooltip,
        onPressed: onPrevious,
        color: AppColors.homeInk,
        icon: const Icon(Icons.chevron_left),
      ),
      IconButton(
        tooltip: CalendarMonthView.nextMonthTooltip,
        onPressed: onNext,
        color: AppColors.homeInk,
        icon: const Icon(Icons.chevron_right),
      ),
    ],
  );
}

/// One day: the number in a circle (coral when selected, coral ring for
/// today) and its entries underneath.
class _DayCell extends StatefulWidget {
  const _DayCell({
    super.key,
    required this.day,
    required this.selected,
    required this.today,
    required this.outside,
    required this.entries,
    required this.wide,
  });

  final DateTime day;
  final bool selected;
  final bool today;

  /// The day belongs to the month before or after the one on show.
  final bool outside;
  final List<CalendarEntry> entries;
  final bool wide;

  @override
  State<_DayCell> createState() => _DayCellState();
}

class _DayCellState extends State<_DayCell> {
  var _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isHoliday = widget.entries.any(
      (entry) => entry.kind == CalendarEntryKind.holiday,
    );
    final isRed = isHoliday || widget.day.weekday == DateTime.sunday;
    final fade = widget.outside ? .35 : 1.0;
    final numberColor =
        widget.selected
            ? Colors.white
            : (isRed ? AppColors.holiday : AppColors.homeInk).withValues(
              alpha: fade,
            );

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: SizedBox.expand(
        child: Column(
          children: [
            const SizedBox(height: 4),
            AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color:
                    widget.selected
                        ? AppColors.coral
                        : _hovered
                        ? AppColors.softGray
                        : null,
                border:
                    widget.today && !widget.selected
                        ? Border.all(color: AppColors.coral, width: 1.5)
                        : null,
              ),
              child: Text(
                '${widget.day.day}',
                style: TextStyle(
                  color: numberColor,
                  fontSize: 14,
                  height: 1,
                  fontWeight:
                      widget.selected || widget.today
                          ? FontWeight.w700
                          : FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(height: 3),
            if (widget.entries.isNotEmpty)
              Opacity(
                opacity: fade,
                child:
                    widget.wide
                        ? _EntryLabel(entries: widget.entries)
                        : _EntryDots(entries: widget.entries),
              ),
          ],
        ),
      ),
    );
  }
}

/// Mobile: one dot per kind of entry on the day, in the kind's colour, so a
/// deadline stays visible next to several events.
class _EntryDots extends StatelessWidget {
  const _EntryDots({required this.entries});

  final List<CalendarEntry> entries;

  @override
  Widget build(BuildContext context) {
    final kinds = {for (final entry in entries) entry.kind};
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final kind in CalendarEntryKind.values)
          if (kinds.contains(kind))
            Container(
              width: 5,
              height: 5,
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              decoration: BoxDecoration(
                color: kind.color,
                shape: BoxShape.circle,
              ),
            ),
      ],
    );
  }
}

/// Tablet and desktop: the first entry's title, "+n" when there are more.
/// In a narrow cell the title shortens and the count stays readable.
class _EntryLabel extends StatelessWidget {
  const _EntryLabel({required this.entries});

  final List<CalendarEntry> entries;

  @override
  Widget build(BuildContext context) {
    final first = entries.first;
    final more = entries.length - 1;
    final style = TextStyle(
      color: first.kind.color,
      fontSize: 11,
      height: 1.2,
      fontWeight: FontWeight.w600,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              first.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
          if (more > 0) Text(' +$more', style: style),
        ],
      ),
    );
  }
}
