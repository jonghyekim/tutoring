/// The holiday service could not be reached or answered with something the
/// app cannot read. The calendar keeps working without holidays.
class HolidayException implements Exception {
  const HolidayException(this.message);

  final String message;

  @override
  String toString() => message;
}
