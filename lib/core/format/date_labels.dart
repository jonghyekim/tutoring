const _weekdayLabels = ['월', '화', '수', '목', '금', '토', '일'];

/// "일" … "토" for [weekday] (`DateTime.monday` … `DateTime.sunday`).
String weekdayLabel(int weekday) => _weekdayLabels[weekday - 1];

/// "2026년 12월".
String monthTitle(DateTime month) => '${month.year}년 ${month.month}월';

/// "12월 25일 (금)".
String dayTitle(DateTime day) =>
    '${day.month}월 ${day.day}일 (${weekdayLabel(day.weekday)})';

/// "오전 9:05", "오후 7:00"; noon is "오후 12:00", midnight "오전 12:00".
String timeLabel(DateTime time) {
  final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
  final minute = time.minute.toString().padLeft(2, '0');
  return '${time.hour < 12 ? '오전' : '오후'} $hour:$minute';
}
