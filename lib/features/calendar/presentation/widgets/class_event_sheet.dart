import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tutoring/core/format/date_labels.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/core/theme/app_tokens.dart';
import 'package:tutoring/core/widgets/app_adaptive_sheet.dart';
import 'package:tutoring/core/widgets/app_date_picker.dart';
import 'package:tutoring/core/widgets/app_picker_field.dart';
import 'package:tutoring/features/calendar/domain/entities/calendar_entry.dart';
import 'package:tutoring/features/calendar/domain/entities/class_event.dart';
import 'package:tutoring/features/calendar/presentation/controllers/calendar_providers.dart';
import 'package:tutoring/features/home/presentation/controllers/home_summary.dart';

enum ClassEventSheetOutcome { saved, deleted }

/// What the sheet did, and the day the event is (or was) on.
typedef ClassEventSheetResult = ({ClassEventSheetOutcome outcome, DateTime day});

/// Form for the tutor to add an event to the class calendar, or to change or
/// delete [event]. Full-width sheet on mobile, inset sheet on tablet,
/// centered dialog on desktop (see [showAppSheet]). Completes with null when
/// it is closed without a change.
Future<ClassEventSheetResult?> showClassEventSheet(
  BuildContext context, {
  required String classId,
  required String userId,
  required DateTime initialDay,
  ClassEvent? event,
}) => showAppSheet<ClassEventSheetResult>(
  context: context,
  builder:
      (_) => ClassEventSheet(
        classId: classId,
        userId: userId,
        initialDay: initialDay,
        event: event,
      ),
);

class ClassEventSheet extends ConsumerStatefulWidget {
  const ClassEventSheet({
    super.key,
    required this.classId,
    required this.userId,
    required this.initialDay,
    this.event,
  });

  final String classId;
  final String userId;

  /// The day a new event starts on (the day selected in the calendar).
  final DateTime initialDay;

  /// The event to edit; null adds a new one.
  final ClassEvent? event;

  static const titleFieldKey = Key('class-event-title');
  static const memoFieldKey = Key('class-event-memo');
  static const dateFieldKey = Key('class-event-date');
  static const timeSwitchKey = Key('class-event-time-switch');
  static const timeFieldKey = Key('class-event-time');
  static const saveButtonKey = Key('class-event-save');
  static const deleteButtonKey = Key('class-event-delete');

  @override
  ConsumerState<ClassEventSheet> createState() => _ClassEventSheetState();
}

class _ClassEventSheetState extends ConsumerState<ClassEventSheet> {
  late final _titleController = TextEditingController(
    text: widget.event?.title ?? '',
  );
  late final _memoController = TextEditingController(
    text: widget.event?.memo ?? '',
  );
  late DateTime _day;

  /// Null for a whole-day event.
  TimeOfDay? _time;
  var _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final existing = widget.event;
    final start = existing?.startAt.toLocal();
    _day = dayOnly(start ?? widget.initialDay);
    if (existing != null && start != null && !existing.allDay) {
      _time = TimeOfDay(hour: start.hour, minute: start.minute);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _memoController.dispose();
    super.dispose();
  }

  DateTime get _now => ref.read(homeClockProvider)();

  Future<void> _pickDay() async {
    final thisYear = _now.year;
    final earliest = DateTime(thisYear - 1);
    final latest = DateTime(thisYear + 2, 12, 31);
    final picked = await showAppDatePicker(
      context: context,
      initialDate: _day,
      // An event from longer ago still opens on its own day.
      firstDate: _day.isBefore(earliest) ? _day : earliest,
      lastDate: _day.isAfter(latest) ? _day : latest,
      helpText: '날짜 선택',
    );
    if (picked != null && mounted) setState(() => _day = dayOnly(picked));
  }

  Future<void> _pickTime() async {
    final current = _time;
    if (current == null) return;
    final picked = await showAppTimePicker(
      context: context,
      initialTime: current,
      helpText: '시작 시간 선택',
    );
    if (picked != null && mounted) setState(() => _time = picked);
  }

  /// Turning the switch on starts from the next full hour.
  void _setTimed(bool timed) => setState(
    () =>
        _time =
            timed ? TimeOfDay(hour: (_now.hour + 1) % 24, minute: 0) : null,
  );

  Future<void> _save() async {
    final titleError = ClassEvent.titleError(_titleController.text);
    if (titleError != null) {
      setState(() => _error = titleError);
      return;
    }
    final now = _now;
    final time = _time;
    final existing = widget.event;
    final event = ClassEvent(
      id: existing?.id ?? '',
      classId: widget.classId,
      title: _titleController.text.trim(),
      memo: _memoController.text.trim(),
      startAt:
          time == null
              ? _day
              : DateTime(_day.year, _day.month, _day.day, time.hour, time.minute),
      allDay: time == null,
      createdBy: existing?.createdBy ?? widget.userId,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(classEventRepositoryProvider).saveEvent(event);
      if (!mounted) return;
      Navigator.pop<ClassEventSheetResult>(context, (
        outcome: ClassEventSheetOutcome.saved,
        day: _day,
      ));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = '일정을 저장하지 못했어요. 잠시 후 다시 시도해주세요.';
      });
    }
  }

  Future<void> _delete() async {
    final existing = widget.event;
    if (existing == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('일정을 삭제할까요?'),
            content: Text('"${existing.title}" 일정이 클래스 캘린더에서 사라져요.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('취소'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.coralDark,
                ),
                child: const Text('삭제'),
              ),
            ],
          ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(classEventRepositoryProvider)
          .deleteEvent(classId: existing.classId, eventId: existing.id);
      if (!mounted) return;
      Navigator.pop<ClassEventSheetResult>(context, (
        outcome: ClassEventSheetOutcome.deleted,
        day: _day,
      ));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = '일정을 삭제하지 못했어요. 잠시 후 다시 시도해주세요.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.event != null;
    final time = _time;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    // The bottom sheet has a drag handle above the title; the dialog does not.
    final top = context.screenType == ScreenType.desktop ? 20.0 : 4.0;
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(28, top, 12, 17),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      editing ? '일정 수정' : '일정 추가',
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '닫기',
                    onPressed: _busy ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close, size: 20),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: AppColors.softGray),
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 24, 28, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _FieldLabel('제목 *'),
                  const SizedBox(height: 7),
                  TextField(
                    key: ClassEventSheet.titleFieldKey,
                    controller: _titleController,
                    maxLength: ClassEvent.maxTitleLength,
                    textInputAction: TextInputAction.next,
                    decoration: _inputDecoration('예: 3주차 스터디 모임'),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  AppPickerField(
                    key: ClassEventSheet.dateFieldKey,
                    icon: Icons.event_outlined,
                    label: '날짜',
                    value: dayTitle(_day),
                    onTap: _busy ? null : _pickDay,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  _TimeSwitch(
                    timed: time != null,
                    onChanged: _busy ? null : _setTimed,
                  ),
                  if (time != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    AppPickerField(
                      key: ClassEventSheet.timeFieldKey,
                      icon: Icons.schedule,
                      label: '시작 시간',
                      value: timeLabel(DateTime(0, 1, 1, time.hour, time.minute)),
                      onTap: _busy ? null : _pickTime,
                    ),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  const _FieldLabel('메모'),
                  const SizedBox(height: 7),
                  TextField(
                    key: ClassEventSheet.memoFieldKey,
                    controller: _memoController,
                    maxLength: ClassEvent.maxMemoLength,
                    minLines: 3,
                    maxLines: 5,
                    decoration: _inputDecoration('장소나 준비물을 적어두세요.'),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      _error!,
                      style: const TextStyle(
                        color: AppColors.coralDark,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    children: [
                      if (editing) ...[
                        OutlinedButton(
                          key: ClassEventSheet.deleteButtonKey,
                          onPressed: _busy ? null : _delete,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.coralDark,
                            side: const BorderSide(color: AppColors.border),
                            minimumSize: const Size(88, 54),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          child: const Text('삭제'),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                      ],
                      Expanded(
                        child: FilledButton(
                          key: ClassEventSheet.saveButtonKey,
                          onPressed: _busy ? null : _save,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.coral,
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: AppColors.coral.withValues(
                              alpha: 0.55,
                            ),
                            disabledForegroundColor: Colors.white,
                            minimumSize: const Size.fromHeight(54),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          child: Text(
                            _busy
                                ? '저장하는 중...'
                                : editing
                                ? '저장'
                                : '일정 추가',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

InputDecoration _inputDecoration(String hint) => InputDecoration(
  hintText: hint,
  // The limit is enforced silently; a counter under each field is noise.
  counterText: '',
  filled: true,
  fillColor: Colors.white,
  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: const BorderSide(color: AppColors.border),
  ),
  enabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: const BorderSide(color: AppColors.border),
  ),
);

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      color: AppColors.textPrimary,
      fontSize: 14,
      fontWeight: FontWeight.w700,
    ),
  );
}

/// "시간 지정" switch; while it is off the event lasts the whole day.
class _TimeSwitch extends StatelessWidget {
  const _TimeSwitch({required this.timed, required this.onChanged});

  final bool timed;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 56),
    padding: const EdgeInsets.only(left: 16, right: 8),
    decoration: BoxDecoration(
      color: AppColors.surface,
      border: Border.all(color: AppColors.border),
      borderRadius: BorderRadius.circular(AppRadius.field),
    ),
    child: Row(
      children: [
        const Icon(Icons.schedule, size: 20, color: AppColors.textSecondary),
        const SizedBox(width: 12),
        const Expanded(
          child: Text(
            '시간 지정',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
          ),
        ),
        Switch(
          key: ClassEventSheet.timeSwitchKey,
          value: timed,
          onChanged: onChanged,
          activeTrackColor: AppColors.coral,
        ),
      ],
    ),
  );
}
