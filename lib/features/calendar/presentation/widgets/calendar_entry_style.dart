import 'package:flutter/material.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/features/calendar/domain/entities/calendar_entry.dart';

/// Colour and caption of each kind of calendar entry, shared by the month
/// grid and the day list.
extension CalendarEntryKindStyle on CalendarEntryKind {
  Color get color => switch (this) {
    CalendarEntryKind.holiday => AppColors.holiday,
    CalendarEntryKind.quizDue => AppColors.coral,
  };

  String get label => switch (this) {
    CalendarEntryKind.holiday => '공휴일',
    CalendarEntryKind.quizDue => '퀴즈 마감',
  };
}
