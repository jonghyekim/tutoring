const _weekdayLabels = ['월', '화', '수', '목', '금', '토', '일'];

/// "일" … "토" for [weekday] (`DateTime.monday` … `DateTime.sunday`).
String weekdayLabel(int weekday) => _weekdayLabels[weekday - 1];

/// "2026년 12월".
String monthTitle(DateTime month) => '${month.year}년 ${month.month}월';

/// "12월 25일 (금)".
String dayTitle(DateTime day) =>
    '${day.month}월 ${day.day}일 (${weekdayLabel(day.weekday)})';
