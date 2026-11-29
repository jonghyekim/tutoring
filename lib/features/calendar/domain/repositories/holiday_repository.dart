import 'package:tutoring/features/calendar/domain/entities/holiday.dart';

abstract interface class HolidayRepository {
  /// Public holidays of [year], earliest first. Throws a `HolidayException`
  /// when they cannot be loaded.
  Future<List<Holiday>> getHolidays(int year);
}
