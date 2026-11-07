import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tutoring/core/theme/app_theme.dart';
import 'package:tutoring/features/auth/domain/entities/auth_user.dart';
import 'package:tutoring/features/auth/domain/entities/user_profile.dart';
import 'package:tutoring/features/auth/domain/entities/user_role.dart';
import 'package:tutoring/features/auth/domain/repositories/auth_repository.dart';
import 'package:tutoring/features/auth/presentation/controllers/auth_providers.dart';
import 'package:tutoring/features/classes/domain/entities/study_class.dart';
import 'package:tutoring/features/classes/domain/repositories/class_repository.dart';
import 'package:tutoring/features/classes/presentation/controllers/class_providers.dart';
import 'package:tutoring/features/notes/domain/entities/note_block.dart';
import 'package:tutoring/features/notes/domain/entities/note_status.dart';
import 'package:tutoring/features/notes/domain/entities/study_annotation.dart';
import 'package:tutoring/features/notes/domain/entities/study_note.dart';
import 'package:tutoring/features/notes/domain/repositories/annotation_repository.dart';
import 'package:tutoring/features/notes/domain/repositories/note_repository.dart';
import 'package:tutoring/features/notes/presentation/controllers/note_providers.dart';
import 'package:tutoring/features/quizzes/domain/entities/quiz_attempt.dart';
import 'package:tutoring/features/quizzes/domain/entities/quiz_question.dart';
import 'package:tutoring/features/quizzes/domain/entities/quiz_status.dart';
import 'package:tutoring/features/quizzes/domain/entities/study_quiz.dart';
import 'package:tutoring/features/quizzes/domain/repositories/quiz_attempt_repository.dart';
import 'package:tutoring/features/quizzes/domain/repositories/quiz_repository.dart';
import 'package:tutoring/features/quizzes/data/quiz_data_providers.dart';

/// In-memory repositories for screen tests. Only the read paths the screens
/// use are implemented; anything else throws through [noSuchMethod].

final testDate = DateTime(2026, 11, 7, 9);

const tutorUser = AuthUser(uid: 'tutor-1', email: 'tutor@example.com');
const tuteeUser = AuthUser(uid: 'tutee-1', email: 'tutee@example.com');

UserProfile profileFor(AuthUser user, UserRole role) => UserProfile(
  uid: user.uid,
  email: user.email,
  name: role == UserRole.tutor ? '김튜터' : '이튜티',
  role: role,
  profileImageUrl: null,
  createdAt: testDate,
);

StudyClass sampleClass({String id = 'class-1', String title = '파이썬 기초 스터디'}) =>
    StudyClass(
      id: id,
      title: title,
      category: '프로그래밍',
      description: '매주 한 주제씩 차근차근 배워요. 질문은 언제든 환영이에요.',
      tutorId: tutorUser.uid,
      tutorName: '김튜터',
      inviteCode: 'ABCD1234',
      recentTopic: '딕셔너리와 집합',
      progress: 0.45,
      memberCount: 5,
      noteCount: 3,
      createdAt: testDate,
    );

StudyNote sampleNote({
  required String id,
  required int week,
  String classId = 'class-1',
  NoteStatus status = NoteStatus.published,
}) => StudyNote(
  id: id,
  classId: classId,
  title: 'Week $week · 딕셔너리와 집합 자료형 정리',
  summary: '키와 값의 쌍으로 데이터를 다루는 방법과 집합 연산을 정리했어요.',
  week: week,
  authorId: tutorUser.uid,
  status: status,
  createdAt: testDate,
  updatedAt: testDate,
  publishedAt: status == NoteStatus.published ? testDate : null,
);

StudyQuiz sampleQuiz({
  required String id,
  String classId = 'class-1',
  QuizStatus status = QuizStatus.published,
}) => StudyQuiz(
  id: id,
  classId: classId,
  title: '딕셔너리 기본 개념 확인 퀴즈',
  description: '이번 주 노트를 읽고 핵심 개념을 점검해보세요.',
  createdBy: tutorUser.uid,
  status: status,
  questionCount: 4,
  createdAt: testDate,
  updatedAt: testDate,
  publishedAt: status == QuizStatus.published ? testDate : null,
  noteId: null,
);

QuizAttempt sampleAttempt({
  required String id,
  required String quizId,
  String userId = 'tutee-1',
  String classId = 'class-1',
}) => QuizAttempt(
  id: id,
  userId: userId,
  classId: classId,
  quizId: quizId,
  noteId: null,
  startedAt: testDate,
  completedAt: testDate.add(const Duration(minutes: 3)),
  totalQuestions: 4,
  correctCount: 3,
  answers: const [],
);

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({required this.user, this.profile});

  final AuthUser? user;
  final UserProfile? profile;

  @override
  Stream<AuthUser?> watchAuthState() => Stream.value(user);

  @override
  Future<UserProfile?> getProfile(String uid) async => profile;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

class FakeClassRepository implements ClassRepository {
  FakeClassRepository(this.classes);

  final List<StudyClass> classes;

  @override
  Stream<List<StudyClass>> watchMyClasses(String userId) =>
      Stream.value(classes);

  @override
  Stream<StudyClass?> watchClass(String classId) => Stream.value(
    classes.cast<StudyClass?>().firstWhere(
      (item) => item!.id == classId,
      orElse: () => null,
    ),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

class FakeNoteRepository implements NoteRepository {
  FakeNoteRepository(this.notes);

  final List<StudyNote> notes;

  @override
  Stream<List<StudyNote>> watchPublishedNotes(String classId) =>
      Stream.value(publishedNotes(notes));

  @override
  Stream<List<StudyNote>> watchAllNotes(String classId) => Stream.value(notes);

  @override
  Future<StudyNote?> getNote(String classId, String noteId) async => notes
      .cast<StudyNote?>()
      .firstWhere((note) => note!.id == noteId, orElse: () => null);

  @override
  Stream<List<NoteBlock>> watchNoteBlocks(String classId, String noteId) =>
      Stream.value(const []);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

class FakeAnnotationRepository implements AnnotationRepository {
  @override
  Stream<List<StudyAnnotation>> watchAnnotations({
    required String userId,
    required String noteId,
  }) => Stream.value(const []);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

class FakeQuizRepository implements QuizRepository {
  FakeQuizRepository(this.quizzes);

  final List<StudyQuiz> quizzes;

  @override
  Stream<List<StudyQuiz>> watchAllQuizzes(String classId) =>
      Stream.value(quizzes);

  @override
  Stream<List<StudyQuiz>> watchPublishedQuizzes(String classId) => Stream.value(
    quizzes
        .where((quiz) => quiz.status == QuizStatus.published)
        .toList(growable: false),
  );

  @override
  Future<StudyQuiz?> getQuiz(String classId, String quizId) async => quizzes
      .cast<StudyQuiz?>()
      .firstWhere((quiz) => quiz!.id == quizId, orElse: () => null);

  @override
  Future<List<QuizQuestion>> getQuestions(String classId, String quizId) async =>
      const [];

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

class FakeQuizAttemptRepository implements QuizAttemptRepository {
  FakeQuizAttemptRepository(this.attempts);

  final List<QuizAttempt> attempts;

  @override
  Stream<List<QuizAttempt>> watchAttempts(String userId) => Stream.value(
    attempts.where((a) => a.userId == userId).toList(growable: false),
  );

  @override
  Stream<List<QuizAttempt>> watchClassAttempts(String classId) => Stream.value(
    attempts.where((a) => a.classId == classId).toList(growable: false),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

/// A signed-in app shell with every repository replaced by a fake.
Widget buildSignedInApp({
  required Widget home,
  required AuthUser user,
  UserRole role = UserRole.tutee,
  List<StudyClass>? classes,
  List<StudyNote>? notes,
  List<StudyQuiz>? quizzes,
  List<QuizAttempt>? attempts,
}) => ProviderScope(
  overrides: [
    authRepositoryProvider.overrideWithValue(
      FakeAuthRepository(user: user, profile: profileFor(user, role)),
    ),
    classRepositoryProvider.overrideWithValue(
      FakeClassRepository(classes ?? [sampleClass()]),
    ),
    noteRepositoryProvider.overrideWithValue(
      FakeNoteRepository(
        notes ??
            [
              sampleNote(id: 'note-3', week: 3),
              sampleNote(id: 'note-2', week: 2),
              sampleNote(id: 'note-1', week: 1, status: NoteStatus.draft),
            ],
      ),
    ),
    annotationRepositoryProvider.overrideWithValue(FakeAnnotationRepository()),
    quizRepositoryProvider.overrideWithValue(
      FakeQuizRepository(
        quizzes ??
            [
              sampleQuiz(id: 'quiz-1'),
              sampleQuiz(id: 'quiz-2', status: QuizStatus.draft),
            ],
      ),
    ),
    quizAttemptRepositoryProvider.overrideWithValue(
      FakeQuizAttemptRepository(
        attempts ?? [sampleAttempt(id: 'attempt-1', quizId: 'quiz-1')],
      ),
    ),
  ],
  child: MaterialApp(theme: AppTheme.light, home: home),
);
