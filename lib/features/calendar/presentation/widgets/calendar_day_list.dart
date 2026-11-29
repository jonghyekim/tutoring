import 'package:flutter/material.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/core/theme/app_tokens.dart';
import 'package:tutoring/features/calendar/domain/entities/calendar_entry.dart';
import 'package:tutoring/features/calendar/presentation/controllers/calendar_entries.dart';
import 'package:tutoring/features/calendar/presentation/widgets/calendar_entry_style.dart';

/// Everything on the selected day, under a "12월 25일 (금)" title.
class CalendarDayList extends StatelessWidget {
  const CalendarDayList({
    super.key,
    required this.day,
    required this.isToday,
    required this.entries,
  });

  final DateTime day;
  final bool isToday;
  final List<CalendarEntry> entries;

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
            child: _EntryTile(entry: entry),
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

class _EntryTile extends StatelessWidget {
  const _EntryTile({required this.entry});

  final CalendarEntry entry;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 56),
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.md,
      vertical: AppSpacing.sm,
    ),
    decoration: BoxDecoration(
      color: AppColors.surface,
      border: Border.all(color: AppColors.border),
      borderRadius: BorderRadius.circular(16),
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
                entry.kind.label,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
