import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tutoring/features/calendar/data/data_sources/class_event_remote_data_source.dart';
import 'package:tutoring/features/calendar/data/data_sources/holiday_remote_data_source.dart';
import 'package:tutoring/features/calendar/data/repositories/firestore_class_event_repository.dart';
import 'package:tutoring/features/calendar/data/repositories/http_holiday_repository.dart';
import 'package:tutoring/features/calendar/domain/repositories/class_event_repository.dart';
import 'package:tutoring/features/calendar/domain/repositories/holiday_repository.dart';

final holidayRepositoryProvider = Provider<HolidayRepository>((ref) {
  final dataSource = HolidayRemoteDataSource();
  ref.onDispose(dataSource.close);
  return HttpHolidayRepository(dataSource);
});

final classEventRepositoryProvider = Provider<ClassEventRepository>((ref) {
  return FirestoreClassEventRepository(
    ClassEventRemoteDataSource(FirebaseFirestore.instance),
  );
});
