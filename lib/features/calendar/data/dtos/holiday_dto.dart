import 'package:tutoring/features/calendar/domain/entities/holiday.dart';

/// One row of Nager.Date's `PublicHolidays` answer:
/// `{"date": "2026-02-17", "localName": "설날", "name": "Lunar New Year",
/// "types": ["Public"], ...}`.
class HolidayDto {
  const HolidayDto({
    required this.date,
    required this.localName,
    required this.name,
    required this.types,
  });

  final String date;
  final String localName;
  final String name;

  /// "Public", "Bank", "School", "Optional", "Observance" ...; empty when
  /// the service sent none.
  final List<String> types;

  /// Null when [json] is not a holiday row.
  static HolidayDto? tryFromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final date = json['date'];
    if (date is! String) return null;
    final types = json['types'];
    return HolidayDto(
      date: date,
      localName: json['localName'] as String? ?? '',
      name: json['name'] as String? ?? '',
      types: types is List ? types.whereType<String>().toList() : const [],
    );
  }

  /// Null when the row has no readable date or name, or is not a day off
  /// (bank-only, school-only and observance days are left out).
  Holiday? toDomain() {
    final parsed = DateTime.tryParse(date);
    final title = localName.trim().isNotEmpty ? localName.trim() : name.trim();
    if (parsed == null || title.isEmpty) return null;
    if (types.isNotEmpty && !types.contains('Public')) return null;
    return Holiday(
      date: DateTime(parsed.year, parsed.month, parsed.day),
      name: title,
    );
  }
}
