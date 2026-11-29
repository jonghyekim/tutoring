import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tutoring/features/calendar/data/data_sources/holiday_remote_data_source.dart';
import 'package:tutoring/features/calendar/data/repositories/http_holiday_repository.dart';
import 'package:tutoring/features/calendar/domain/repositories/holiday_repository.dart';

final holidayRepositoryProvider = Provider<HolidayRepository>((ref) {
  final dataSource = HolidayRemoteDataSource();
  ref.onDispose(dataSource.close);
  return HttpHolidayRepository(dataSource);
});
