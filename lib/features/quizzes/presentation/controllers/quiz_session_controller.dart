import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tutoring/features/quizzes/data/quiz_data_providers.dart';
import 'package:tutoring/features/quizzes/domain/entities/quiz_answer.dart';
import 'package:tutoring/features/quizzes/domain/entities/quiz_attempt.dart';
import 'package:tutoring/features/quizzes/domain/entities/quiz_question.dart';
import 'package:tutoring/features/quizzes/domain/entities/quiz_status.dart';
import 'package:tutoring/features/quizzes/domain/entities/study_quiz.dart';
import 'package:tutoring/features/quizzes/domain/repositories/quiz_attempt_repository.dart';
import 'package:tutoring/features/quizzes/domain/repositories/quiz_repository.dart';

typedef QuizSessionArgs = ({
  String userId,
  String classId,
  String quizId,
  String? questionId,
  String? noteId,
});

final quizSessionControllerProvider = StateNotifierProvider.autoDispose.family<
    QuizSessionController, QuizSessionState, QuizSessionArgs>((ref, args) {
  return QuizSessionController(
    quizRepository: ref.watch(quizRepositoryProvider),
    attemptRepository: ref.watch(quizAttemptRepositoryProvider),
    args: args,
  );
});

class QuizSessionState {
  const QuizSessionState({
    required this.quiz,
    required this.questions,
    required this.currentQuestionIndex,
    required this.selectedAnswer,
    required this.isAnswerChecked,
    required this.answers,
    required this.startedAt,
    required this.isLoading,
    required this.isSubmitting,
    required this.attemptId,
    required this.errorMessage,
  });

  factory QuizSessionState.initial() => QuizSessionState(
    quiz: null,
    questions: const [],
    currentQuestionIndex: 0,
    selectedAnswer: null,
    isAnswerChecked: false,
    answers: const [],
    startedAt: DateTime.now(),
    isLoading: true,
    isSubmitting: false,
    attemptId: null,
    errorMessage: null,
  );

  final StudyQuiz? quiz;
  final List<QuizQuestion> questions;
  final int currentQuestionIndex;
  final int? selectedAnswer;
  final bool isAnswerChecked;
  final List<QuizAnswer> answers;
  final DateTime startedAt;
  final bool isLoading;
  final bool isSubmitting;
  final String? attemptId;
  final String? errorMessage;

  QuizQuestion? get currentQuestion =>
      currentQuestionIndex >= 0 && currentQuestionIndex < questions.length
          ? questions[currentQuestionIndex]
          : null;

  bool get isComplete => attemptId != null;
  bool get isQuickCheck => questions.length == 1;
  int get correctCount => answers.where((answer) => answer.isCorrect).length;

  QuizAnswer? get currentAnswer {
    final question = currentQuestion;
    if (question == null) return null;
    for (final answer in answers.reversed) {
      if (answer.questionId == question.id) return answer;
    }
    return null;
  }

  QuizSessionState copyWith({
    StudyQuiz? quiz,
    List<QuizQuestion>? questions,
    int? currentQuestionIndex,
    int? selectedAnswer,
    bool? isAnswerChecked,
    List<QuizAnswer>? answers,
    DateTime? startedAt,
    bool? isLoading,
    bool? isSubmitting,
    String? attemptId,
    String? errorMessage,
    bool clearSelectedAnswer = false,
    bool clearError = false,
  }) => QuizSessionState(
    quiz: quiz ?? this.quiz,
    questions: questions ?? this.questions,
    currentQuestionIndex: currentQuestionIndex ?? this.currentQuestionIndex,
    selectedAnswer: clearSelectedAnswer
        ? null
        : selectedAnswer ?? this.selectedAnswer,
    isAnswerChecked: isAnswerChecked ?? this.isAnswerChecked,
    answers: answers ?? this.answers,
    startedAt: startedAt ?? this.startedAt,
    isLoading: isLoading ?? this.isLoading,
    isSubmitting: isSubmitting ?? this.isSubmitting,
    attemptId: attemptId ?? this.attemptId,
    errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
  );
}

class QuizSessionController extends StateNotifier<QuizSessionState> {
  QuizSessionController({
    required this.quizRepository,
    required this.attemptRepository,
    required this.args,
  }) : super(QuizSessionState.initial()) {
    _load();
  }

  final QuizRepository quizRepository;
  final QuizAttemptRepository attemptRepository;
  final QuizSessionArgs args;

  Future<void> _load() async {
    try {
      final quiz = await quizRepository.getQuiz(args.classId, args.quizId);
      final allQuestions = await quizRepository.getQuestions(
        args.classId,
        args.quizId,
      );
      if (quiz == null || quiz.status != QuizStatus.published) {
        throw StateError('published quiz not found');
      }
      final questions = args.questionId == null
          ? allQuestions
          : allQuestions
              .where((question) => question.id == args.questionId)
              .toList(growable: false);
      if (questions.isEmpty) throw StateError('question not found');
      if (questions.any((question) => !question.isValid)) {
        throw StateError('invalid published question');
      }
      if (!mounted) return;
      state = state.copyWith(
        quiz: quiz,
        questions: questions,
        isLoading: false,
        clearError: true,
      );
    } catch (_) {
      if (!mounted) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: '퀴즈를 불러오지 못했어요.',
      );
    }
  }

  void selectAnswer(int index) {
    if (state.isAnswerChecked || state.isSubmitting || state.isComplete) return;
    final question = state.currentQuestion;
    if (question == null || index < 0 || index >= question.options.length) return;
    state = state.copyWith(selectedAnswer: index, clearError: true);
  }

  Future<void> checkAnswer() async {
    if (state.isAnswerChecked || state.selectedAnswer == null) return;
    final question = state.currentQuestion;
    if (question == null) return;
    final answer = QuizAnswer(
      questionId: question.id,
      selectedAnswer: state.selectedAnswer!,
      isCorrect: state.selectedAnswer == question.correctOptionIndex,
      answeredAt: DateTime.now(),
    );
    state = state.copyWith(
      isAnswerChecked: true,
      answers: [...state.answers, answer],
      clearError: true,
    );
    if (args.questionId != null) await _complete();
  }

  Future<void> next() async {
    if (!state.isAnswerChecked || state.isSubmitting || state.isComplete) return;
    if (state.currentQuestionIndex >= state.questions.length - 1) {
      await _complete();
      return;
    }
    state = state.copyWith(
      currentQuestionIndex: state.currentQuestionIndex + 1,
      isAnswerChecked: false,
      clearSelectedAnswer: true,
      clearError: true,
    );
  }

  Future<void> _complete() async {
    if (state.isSubmitting || state.isComplete) return;
    final quiz = state.quiz;
    if (quiz == null || state.answers.length != state.questions.length) return;
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      final attempt = QuizAttempt(
        id: '',
        userId: args.userId,
        classId: args.classId,
        quizId: args.quizId,
        noteId: args.noteId ?? quiz.noteId,
        startedAt: state.startedAt,
        completedAt: DateTime.now(),
        totalQuestions: state.questions.length,
        correctCount: state.correctCount,
        answers: state.answers,
      );
      final attemptId = await attemptRepository.createAttempt(attempt);
      if (!mounted) return;
      state = state.copyWith(
        attemptId: attemptId,
        isSubmitting: false,
        clearError: true,
      );
    } catch (_) {
      if (!mounted) return;
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: '풀이 결과를 저장하지 못했어요. 다시 시도해주세요.',
      );
    }
  }

  Future<void> retrySubmit() => _complete();
}
