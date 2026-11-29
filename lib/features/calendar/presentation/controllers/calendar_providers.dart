import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tutoring/features/calendar/data/calendar_data_providers.dart';
import 'package:tutoring/features/calendar/domain/entities/holiday.dart';

export 'package:tutoring/features/calendar/data/calendar_data_providers.dart'
    show holidayRepositoryProvider;

/// Public holidays of one year. Kept for the life of the app, so each year
/// is requested once; invalidate it to retry after a failure.
final holidaysProvider = FutureProvider.family<List<Holiday>, int>((ref, year) {
  return ref.watch(holidayRepositoryProvider).getHolidays(year);
});
