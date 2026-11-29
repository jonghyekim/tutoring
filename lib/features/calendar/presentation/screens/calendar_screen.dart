import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:tutoring/core/router/app_routes.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/core/theme/app_tokens.dart';
import 'package:tutoring/core/widgets/app_page_frame.dart';
import 'package:tutoring/core/widgets/app_responsive_scaffold.dart';
import 'package:tutoring/features/auth/domain/entities/user_role.dart';
import 'package:tutoring/features/auth/presentation/controllers/auth_providers.dart';
import 'package:tutoring/features/calendar/domain/entities/calendar_entry.dart';
import 'package:tutoring/features/calendar/domain/entities/class_event.dart';
import 'package:tutoring/features/calendar/presentation/controllers/calendar_entries.dart';
import 'package:tutoring/features/calendar/presentation/controllers/calendar_providers.dart';
import 'package:tutoring/features/calendar/presentation/widgets/calendar_day_list.dart';
import 'package:tutoring/features/calendar/presentation/widgets/calendar_entry_style.dart';
import 'package:tutoring/features/calendar/presentation/widgets/calendar_month_view.dart';
import 'package:tutoring/features/calendar/presentation/widgets/class_event_sheet.dart';
import 'package:tutoring/features/classes/presentation/controllers/class_providers.dart';
import 'package:tutoring/features/classes/presentation/widgets/class_menu.dart';
import 'package:tutoring/features/home/presentation/controllers/home_summary.dart';
import 'package:tutoring/features/home/presentation/widgets/home_bottom_nav.dart';

const _classAssetRoot = 'assets/images/classes';

/// Month calendar with the selected day's entries underneath.
///
/// Without a [classId] it is the 캘린더 tab next to 홈 and 마이 and only
/// shows what the classes scheduled; with one it is the 일정 page of that
/// class, carries the class menu, and lets the class tutor add, change and
/// delete events. Figma Page 2 has no calendar frame, so it is composed from
/// the Page 2 cards.
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key, this.classId});

  final String? classId;

  static const holidayRetryKey = Key('calendar-holiday-retry');
  static const addEventKey = Key('calendar-add-event');

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  /// Null until the user moves; the calendar then follows today.
  DateTime? _focusedDay;
  DateTime? _selectedDay;

  /// Selects [day] and turns to its month.
  void _showDay(DateTime day) => setState(() {
    _selectedDay = day;
    _focusedDay = day;
  });

  /// Opens the add / edit form and afterwards shows the day the event is on.
  Future<void> _openEventSheet({
    required String classId,
    required String userId,
    required DateTime day,
    ClassEvent? event,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await showClassEventSheet(
      context,
      classId: classId,
      userId: userId,
      initialDay: day,
      event: event,
    );
    if (result == null || !mounted) return;
    final saved = result.outcome == ClassEventSheetOutcome.saved;
    if (saved) _showDay(result.day);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(saved ? '일정을 저장했어요.' : '일정을 삭제했어요.')),
      );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).asData?.value;
    if (user == null) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(child: CircularProgressIndicator(color: AppColors.coral)),
      );
    }

    final today = dayOnly(ref.watch(homeClockProvider)());
    final focusedDay = _focusedDay ?? today;
    final selectedDay = _selectedDay ?? today;

    final years = visibleYears(focusedDay);
    final holidayStates = [
      for (final year in years) ref.watch(holidaysProvider(year)),
    ];
    final classId = widget.classId;
    final scope = (userId: user.uid, classId: classId);
    final entriesByDay = groupEntriesByDay([
      for (final state in holidayStates)
        for (final holiday in state.asData?.value ?? const [])
          CalendarEntry.fromHoliday(holiday),
      ...ref.watch(calendarClassEntriesProvider(scope)),
    ]);
    final holidaysFailed = holidayStates.any((state) => state.hasError);

    // The tutor of a class edits its quizzes; everyone else solves them.
    final role = ref.watch(userProfileProvider(user.uid)).asData?.value?.role;
    final tutoredClassIds = {
      if (role == UserRole.tutor)
        for (final item in ref.watch(calendarClassesProvider(scope)))
          if (item.tutorId == user.uid) item.id,
    };
    // Events are managed in the class calendar by that class's tutor only.
    final canEditEvents = classId != null && tutoredClassIds.contains(classId);
    bool canOpen(CalendarEntry entry) => switch (entry.kind) {
      CalendarEntryKind.holiday => false,
      CalendarEntryKind.classEvent => canEditEvents && entry.canOpen,
      CalendarEntryKind.quizDue => entry.canOpen,
    };
    void openEntry(CalendarEntry entry) {
      final entryClassId = entry.classId;
      final targetId = entry.targetId;
      if (entryClassId == null || targetId == null) return;
      switch (entry.kind) {
        case CalendarEntryKind.holiday:
          return;
        case CalendarEntryKind.classEvent:
          final events =
              ref.read(classEventsProvider(entryClassId)).asData?.value ??
              const <ClassEvent>[];
          for (final event in events) {
            if (event.id == targetId) {
              _openEventSheet(
                classId: entryClassId,
                userId: user.uid,
                day: entry.day,
                event: event,
              );
              return;
            }
          }
        case CalendarEntryKind.quizDue:
          context.push(
            tutoredClassIds.contains(entryClassId)
                ? AppRoutes.editTutorQuiz(entryClassId, targetId)
                : AppRoutes.solveQuiz(entryClassId, targetId),
          );
      }
    }

    final compact = context.screenType == ScreenType.mobile;
    final VoidCallback? addEvent =
        canEditEvents
            ? () => _openEventSheet(
              classId: classId,
              userId: user.uid,
              day: selectedDay,
            )
            : null;

    final body = AppPageBody(
      children: [
        if (classId != null) ...[
          AppPageHeading(
            title: '일정',
            subtitle: '날짜를 누르면 그날의 일정을 볼 수 있어요.',
            // On mobile the same action is the button pinned at the bottom.
            action:
                addEvent == null || compact
                    ? null
                    : AppHeadingButton(
                      key: CalendarScreen.addEventKey,
                      label: '일정 추가',
                      onPressed: addEvent,
                    ),
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
        _MonthCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CalendarMonthView(
                focusedDay: focusedDay,
                selectedDay: selectedDay,
                today: today,
                entriesByDay: entriesByDay,
                onDaySelected:
                    (selected, focused) => setState(() {
                      _selectedDay = selected;
                      _focusedDay = focused;
                    }),
                onMonthChanged: (month) => setState(() => _focusedDay = month),
              ),
              const _Legend(),
            ],
          ),
        ),
        if (holidaysFailed) ...[
          const SizedBox(height: AppSpacing.sm),
          _HolidayNotice(
            onRetry: () {
              for (final year in years) {
                ref.invalidate(holidaysProvider(year));
              }
            },
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        CalendarDayList(
          day: selectedDay,
          isToday: selectedDay == today,
          entries: entriesByDay[selectedDay] ?? const [],
          showClassNames: classId == null,
          canOpen: canOpen,
          onOpen: openEntry,
        ),
        const SizedBox(height: AppSpacing.xl),
        const Text(
          '공휴일 정보 · Nager.Date 오픈소스 API',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textFaint, fontSize: 12),
        ),
      ],
    );

    if (classId == null) {
      return AppResponsiveScaffold(
        leading: IconButton(
          tooltip: '홈으로',
          onPressed: () => context.go(AppRoutes.home),
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text('캘린더'),
        body: body,
        bottomNavigationBar:
            context.screenType == ScreenType.desktop
                ? null
                : const HomeBottomNav(selected: HomeTab.calendar),
      );
    }

    final studyClass = ref.watch(studyClassProvider(classId)).asData?.value;
    final isTutor = tutoredClassIds.contains(classId);
    return AppResponsiveScaffold(
      bottomBar:
          addEvent == null || !compact
              ? null
              : FilledButton.icon(
                key: CalendarScreen.addEventKey,
                onPressed: addEvent,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.coral,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(AppLayout.minTouchHeight),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('일정 추가'),
              ),
      menu:
          studyClass == null
              ? null
              : isTutor
              ? TutorClassMenu(
                studyClass: studyClass,
                selected: ClassMenuItem.calendar,
              )
              : StudentClassMenu(
                studyClass: studyClass,
                selected: ClassMenuItem.calendar,
              ),
      menuIcon: SvgPicture.asset('$_classAssetRoot/menu.svg', width: 18),
      title: _ClassTitle(title: studyClass?.title ?? '일정'),
      body: body,
    );
  }
}

/// White card around the month grid; tighter padding on mobile so seven
/// columns keep a comfortable width.
class _MonthCard extends StatelessWidget {
  const _MonthCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final compact = context.screenType == ScreenType.mobile;
    return Container(
      padding: EdgeInsets.fromLTRB(
        compact ? AppSpacing.xs : AppSpacing.md,
        AppSpacing.xs,
        compact ? AppSpacing.xs : AppSpacing.md,
        AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: child,
    );
  }
}

/// What the colours in the grid mean: one dot and caption per entry kind.
class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.xs,
      AppSpacing.xxs,
      AppSpacing.xs,
      0,
    ),
    child: Wrap(
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.xxs,
      children: [
        for (final kind in CalendarEntryKind.values)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: kind.color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                kind.label,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
      ],
    ),
  );
}

/// Shown when the holiday service did not answer; the calendar itself keeps
/// working.
class _HolidayNotice extends StatelessWidget {
  const _HolidayNotice({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.only(left: AppSpacing.md, right: AppSpacing.xxs),
    decoration: BoxDecoration(
      color: AppColors.noteMemo,
      border: Border.all(color: AppColors.border),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        const Icon(Icons.info_outline, size: 18, color: AppColors.homeBrown),
        const SizedBox(width: AppSpacing.xs),
        const Expanded(
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Text(
              '공휴일 정보를 불러오지 못했어요.',
              style: TextStyle(color: AppColors.homeBrown, fontSize: 13),
            ),
          ),
        ),
        TextButton(
          key: CalendarScreen.holidayRetryKey,
          onPressed: onRetry,
          style: TextButton.styleFrom(
            foregroundColor: AppColors.homeBrown,
            minimumSize: const Size(64, AppLayout.minTouchHeight),
          ),
          child: const Text(
            '다시 시도',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}

class _ClassTitle extends StatelessWidget {
  const _ClassTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 8,
        height: 8,
        decoration: const BoxDecoration(
          color: AppColors.coral,
          shape: BoxShape.circle,
        ),
      ),
      const SizedBox(width: AppSpacing.xs),
      Flexible(
        child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    ],
  );
}
