import 'package:flutter_test/flutter_test.dart';
import 'package:tutoring/features/classes/domain/entities/study_class.dart';

void main() {
  test('progressPercent rounds a normalized progress value', () {
    final studyClass = StudyClass(
      id: 'class-id',
      title: 'Python Study',
      category: 'STUDY',
      description: 'Python 기초 학습',
      tutorId: 'tutor-id',
      tutorName: 'Tutor',
      inviteCode: 'STUDY-ABC123',
      recentTopic: 'Dictionary',
      progress: 0.654,
      memberCount: 1,
      noteCount: 0,
      createdAt: DateTime(2026),
    );

    expect(studyClass.progressPercent, 65);
  });
}
