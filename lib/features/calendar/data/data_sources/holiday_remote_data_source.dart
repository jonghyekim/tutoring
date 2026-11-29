import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:tutoring/features/calendar/data/dtos/holiday_dto.dart';
import 'package:tutoring/features/calendar/domain/errors/holiday_exception.dart';

/// Reads public holidays from Nager.Date (https://date.nager.at), an open
/// source holiday API that needs no key. Only the year and the country code
/// leave the app.
class HolidayRemoteDataSource {
  HolidayRemoteDataSource({
    http.Client? client,
    this.countryCode = 'KR',
    this.timeout = const Duration(seconds: 10),
  }) : _client = client ?? http.Client();

  static const _host = 'date.nager.at';

  /// ISO 3166-1 alpha-2 code of the country whose holidays are read.
  final String countryCode;
  final Duration timeout;
  final http.Client _client;

  Uri uriFor(int year) =>
      Uri.https(_host, '/api/v3/PublicHolidays/$year/$countryCode');

  Future<List<HolidayDto>> fetchHolidays(int year) async {
    try {
      final response = await _client
          .get(
            uriFor(year),
            headers: const <String, String>{'Accept': 'application/json'},
          )
          .timeout(timeout);
      if (response.statusCode != 200) {
        throw HolidayException(
          '공휴일 정보를 불러오지 못했어요. (${response.statusCode})',
        );
      }
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! List) {
        throw const HolidayException('공휴일 응답 형식을 확인할 수 없어요.');
      }
      return [
        for (final row in decoded)
          if (HolidayDto.tryFromJson(row) case final dto?) dto,
      ];
    } on TimeoutException {
      throw const HolidayException('공휴일 서버 응답 시간이 초과됐어요.');
    } on http.ClientException {
      throw const HolidayException('공휴일 서버에 연결할 수 없어요.');
    } on FormatException {
      throw const HolidayException('공휴일 응답 형식을 확인할 수 없어요.');
    }
  }

  void close() => _client.close();
}
