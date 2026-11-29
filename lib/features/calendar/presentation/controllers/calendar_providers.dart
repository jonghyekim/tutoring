import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tutoring/features/calendar/data/calendar_data_providers.dart';
import 'package:tutoring/features/calendar/domain/entities/calendar_entry.dart';
import 'package:tutoring/features/calendar/domain/entities/class_event.dart';
import 'package:tutoring/features/calendar/domain/entities/holiday.dart';
import 'package:tutoring/features/calendar/presentation/controllers/calendar_entries.dart';
import 'package:tutoring/features/classes/domain/entities/study_class.dart';
import 'package:tutoring/features/classes/presentation/controllers/class_providers.dart';
import 'package:tutoring/features/quizzes/domain/entities/study_quiz.dart';
import 'package:tutoring/features/quizzes/presentation/controllers/quiz_providers.dart';

export 'package:tutoring/features/calendar/data/calendar_data_providers.dart'
    show classEventRepositoryProvider, holidayRepositoryProvider;

/// Public holidays of one year. Kept for the life of the app, so each year
/// is requested once; invalidate it to retry after a failure.
final holidaysProvider = FutureProvider.family<List<Holiday>, int>((ref, year) {
  return ref.watch(holidayRepositoryProvider).getHolidays(year);
});

/// What the tutor scheduled in one class, earliest first.
final classEventsProvider = StreamProvider.family<List<ClassEvent>, String>((
  ref,
  classId,
) {
  return ref.watch(classEventRepositoryProvider).watchClassEvents(classId);
});

/// Whose calendar: every class of [userId], or only [classId].
typedef CalendarScope = ({String userId, String? classId});

/// Classes whose entries the calendar of [CalendarScope] shows. Empty while
/// they are loading.
final calendarClassesProvider =
    Provider.family<List<StudyClass>, CalendarScope>((ref, scope) {
      final classId = scope.classId;
      if (classId == null) {
        return ref.watch(myClassesProvider(scope.userId)).asData?.value ??
            const <StudyClass>[];
      }
      final studyClass = ref.watch(studyClassProvider(classId)).asData?.value;
      return [if (studyClass != null) studyClass];
    });

/// Everything the classes put on the calendar: the tutor's events and the
/// quiz deadlines. A class whose data is still loading, or cannot be read,
/// contributes nothing.
final calendarClassEntriesProvider =
    Provider.family<List<CalendarEntry>, CalendarScope>((ref, scope) {
      return [
        for (final studyClass in ref.watch(calendarClassesProvider(scope))) ...[
          ...classEventEntries(
            studyClass,
            ref.watch(classEventsProvider(studyClass.id)).asData?.value ??
                const <ClassEvent>[],
          ),
          ...quizDueEntries(
            studyClass,
            ref.watch(publishedQuizzesProvider(studyClass.id)).asData?.value ??
                const <StudyQuiz>[],
          ),
        ],
      ];
    });
