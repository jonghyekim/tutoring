import 'package:tutoring/features/calendar/data/data_sources/holiday_remote_data_source.dart';
import 'package:tutoring/features/calendar/domain/entities/holiday.dart';
import 'package:tutoring/features/calendar/domain/repositories/holiday_repository.dart';

class HttpHolidayRepository implements HolidayRepository {
  const HttpHolidayRepository(this._remoteDataSource);

  final HolidayRemoteDataSource _remoteDataSource;

  @override
  Future<List<Holiday>> getHolidays(int year) async {
    final rows = await _remoteDataSource.fetchHolidays(year);
    return [
      for (final row in rows)
        if (row.toDomain() case final holiday?) holiday,
    ]..sort((a, b) => a.date.compareTo(b.date));
  }
}
