import 'package:flutter/material.dart';
import 'package:tutoring/core/format/date_labels.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/core/theme/app_tokens.dart';
import 'package:tutoring/features/calendar/domain/entities/calendar_entry.dart';
import 'package:tutoring/features/calendar/presentation/widgets/calendar_entry_style.dart';

/// Everything on the selected day, under a "12월 25일 (금)" title.
class CalendarDayList extends StatelessWidget {
  const CalendarDayList({
    super.key,
    required this.day,
    required this.isToday,
    required this.entries,
    required this.canOpen,
    required this.onOpen,
    this.showClassNames = false,
  });

  final DateTime day;
  final bool isToday;
  final List<CalendarEntry> entries;

  /// Whether tapping [CalendarEntry] leads somewhere for this viewer.
  final bool Function(CalendarEntry entry) canOpen;

  /// An entry that [canOpen] was tapped.
  final ValueChanged<CalendarEntry> onOpen;

  /// Adds the class to each line; on when several classes share the list.
  final bool showClassNames;

  /// Key of the line for [entry]; tests tap it.
  static Key entryKey(CalendarEntry entry) =>
      Key('calendar-entry-${entry.kind.name}-${entry.targetId ?? entry.title}');

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Flexible(
            child: Text(
              dayTitle(day),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.homeInk,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                letterSpacing: -.3,
              ),
            ),
          ),
          if (isToday) ...[
            const SizedBox(width: AppSpacing.xs),
            const _TodayChip(),
          ],
        ],
      ),
      const SizedBox(height: AppSpacing.sm),
      if (entries.isEmpty)
        const _EmptyDay()
      else
        for (final entry in entries)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xs),
            child: _EntryTile(
              key: CalendarDayList.entryKey(entry),
              entry: entry,
              showClassName: showClassNames,
              onOpen: canOpen(entry) ? () => onOpen(entry) : null,
            ),
          ),
    ],
  );
}

class _TodayChip extends StatelessWidget {
  const _TodayChip();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: AppColors.coralSoft,
      borderRadius: BorderRadius.circular(999),
    ),
    child: const Text(
      '오늘',
      style: TextStyle(
        color: AppColors.homeBrown,
        fontSize: 11,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _EmptyDay extends StatelessWidget {
  const _EmptyDay();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.md,
      vertical: AppSpacing.xl,
    ),
    decoration: BoxDecoration(
      color: AppColors.softGray,
      borderRadius: BorderRadius.circular(16),
    ),
    child: const Text(
      '이 날은 일정이 없어요.',
      textAlign: TextAlign.center,
      style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
    ),
  );
}

/// One entry: a bar in the kind's colour, the title, "클래스 일정 · 오후 7:00 ·
/// 클래스" underneath, then the note. Entries that lead somewhere are
/// tappable and end in a chevron.
class _EntryTile extends StatelessWidget {
  const _EntryTile({
    super.key,
    required this.entry,
    required this.showClassName,
    required this.onOpen,
  });

  final CalendarEntry entry;
  final bool showClassName;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final className = entry.className;
    final time = entry.time;
    final note = entry.note;
    final caption = [
      entry.kind.label,
      if (time != null) timeLabel(time),
      if (showClassName && className != null && className.isNotEmpty) className,
    ].join(' · ');
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: AppColors.border),
        borderRadius: BorderRadius.circular(16),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        hoverColor: AppColors.softGray,
        mouseCursor:
            onOpen == null
                ? SystemMouseCursors.basic
                : SystemMouseCursors.click,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 32,
                  decoration: BoxDecoration(
                    color: entry.kind.color,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        entry.title,
                        style: const TextStyle(
                          color: AppColors.homeInk,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        caption,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      if (note != null && note.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          note,
                          style: const TextStyle(
                            color: AppColors.homeMuted,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (onOpen != null) ...[
                  const SizedBox(width: AppSpacing.xs),
                  const Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: AppColors.textFaint,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
