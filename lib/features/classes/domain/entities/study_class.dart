class StudyClass {
  const StudyClass({
    required this.id,
    required this.title,
    required this.category,
    required this.description,
    required this.tutorId,
    required this.tutorName,
    required this.inviteCode,
    required this.recentTopic,
    required this.progress,
    required this.memberCount,
    required this.noteCount,
    required this.createdAt,
  }) : assert(progress >= 0 && progress <= 1);

  final String id;
  final String title;
  final String category;
  final String description;
  final String tutorId;
  final String tutorName;
  final String inviteCode;
  final String recentTopic;
  final double progress;
  final int memberCount;
  final int noteCount;
  final DateTime createdAt;

  int get progressPercent => (progress * 100).round();
}
