import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tutoring/features/calendar/data/data_sources/holiday_remote_data_source.dart';
import 'package:tutoring/features/calendar/data/dtos/holiday_dto.dart';
import 'package:tutoring/features/calendar/data/repositories/http_holiday_repository.dart';
import 'package:tutoring/features/calendar/domain/errors/holiday_exception.dart';

/// Shape of https://date.nager.at/api/v3/PublicHolidays/2026/KR.
const _rows = [
  {
    'date': '2026-12-25',
    'localName': '크리스마스',
    'name': 'Christmas Day',
    'countryCode': 'KR',
    'global': true,
    'types': ['Public'],
  },
  {
    'date': '2026-01-01',
    'localName': '새해',
    'name': "New Year's Day",
    'countryCode': 'KR',
    'global': true,
    'types': ['Public'],
  },
];

http.Response _json(Object body, {int status = 200}) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: const {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  group('HolidayRemoteDataSource', () {
    test('asks Nager.Date for the year and country, nothing else', () async {
      late http.Request seen;
      final dataSource = HolidayRemoteDataSource(
        client: MockClient((request) async {
          seen = request;
          return _json(_rows);
        }),
      );

      final rows = await dataSource.fetchHolidays(2026);

      expect(seen.method, 'GET');
      expect(
        seen.url.toString(),
        'https://date.nager.at/api/v3/PublicHolidays/2026/KR',
      );
      expect(seen.body, isEmpty);
      expect(rows.map((row) => row.localName), ['크리스마스', '새해']);
    });

    test('rows that are not holidays are skipped', () async {
      final dataSource = HolidayRemoteDataSource(
        client: MockClient(
          (_) async => _json([
            _rows.first,
            'not a row',
            {'localName': '날짜 없음'},
          ]),
        ),
      );

      expect(await dataSource.fetchHolidays(2026), hasLength(1));
    });

    test('an error status, a bad body and a timeout all throw', () async {
      final failing = <String, HolidayRemoteDataSource>{
        'status': HolidayRemoteDataSource(
          client: MockClient((_) async => _json(const [], status: 400)),
        ),
        'not json': HolidayRemoteDataSource(
          client: MockClient((_) async => http.Response('<html>', 200)),
        ),
        'not a list': HolidayRemoteDataSource(
          client: MockClient((_) async => _json(const {'title': 'oops'})),
        ),
        'offline': HolidayRemoteDataSource(
          client: MockClient(
            (_) async => throw http.ClientException('no network'),
          ),
        ),
        'timeout': HolidayRemoteDataSource(
          client: MockClient((_) => Completer<http.Response>().future),
          timeout: const Duration(milliseconds: 10),
        ),
      };

      for (final entry in failing.entries) {
        await expectLater(
          entry.value.fetchHolidays(2026),
          throwsA(isA<HolidayException>()),
          reason: entry.key,
        );
      }
    });
  });

  group('HolidayDto', () {
    HolidayDto dto({
      String date = '2026-12-25',
      String localName = '크리스마스',
      String name = 'Christmas Day',
      List<String> types = const ['Public'],
    }) => HolidayDto(
      date: date,
      localName: localName,
      name: name,
      types: types,
    );

    test('becomes a holiday at local midnight with the local name', () {
      final holiday = dto().toDomain()!;
      expect(holiday.date, DateTime(2026, 12, 25));
      expect(holiday.date.isUtc, isFalse);
      expect(holiday.name, '크리스마스');
    });

    test('falls back to the English name', () {
      expect(dto(localName: ' ').toDomain()!.name, 'Christmas Day');
    });

    test('unreadable dates, nameless rows and non-public days are dropped', () {
      expect(dto(date: 'soon').toDomain(), isNull);
      expect(dto(localName: '', name: '').toDomain(), isNull);
      expect(dto(types: const ['Observance']).toDomain(), isNull);
      expect(dto(types: const ['Bank', 'Public']).toDomain(), isNotNull);
      expect(dto(types: const []).toDomain(), isNotNull);
    });
  });

  test('HttpHolidayRepository returns the holidays earliest first', () async {
    final repository = HttpHolidayRepository(
      HolidayRemoteDataSource(client: MockClient((_) async => _json(_rows))),
    );

    final holidays = await repository.getHolidays(2026);

    expect(holidays.map((holiday) => holiday.name), ['새해', '크리스마스']);
    expect(holidays.first.date, DateTime(2026, 1, 1));
  });
}
