/// Standard categories used when creating and filtering study classes.
abstract final class StudyClassCategories {
  static const String all = '전체';
  static const String defaultCategory = '프로그래밍';
  static const String other = '기타';

  static const List<String> values = <String>[
    '프로그래밍',
    '어학',
    '수학·과학',
    '자격증·시험',
    '디자인',
    '취업·면접',
    other,
  ];

  static const List<String> filterOptions = <String>[all, ...values];

  /// Returns true when a class with [classCategory] belongs to [selectedFilter].
  ///
  /// Legacy or custom categories (such as `'STUDY'`) always match [all], and
  /// are grouped under [other] when filtering by category.
  static bool matches(String classCategory, String selectedFilter) {
    if (selectedFilter == all) return true;
    final normalized = classCategory.trim();
    if (normalized == selectedFilter) return true;
    if (selectedFilter == other && !values.contains(normalized)) {
      return true;
    }
    return false;
  }
}

class StudyClass {
  const StudyClass({
    required this.id,
    required this.title,
    required this.category,
    required this.description,
    required this.tutorId,
    required this.tutorName,
    required this.inviteCode,
    required this.memberCount,
    required this.noteCount,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String category;
  final String description;
  final String tutorId;
  final String tutorName;
  final String inviteCode;
  final int memberCount;
  final int noteCount;
  final DateTime createdAt;
}
