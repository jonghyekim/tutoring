import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tutoring/features/quizzes/data/quiz_data_providers.dart';
import 'package:tutoring/features/quizzes/domain/entities/quiz_answer.dart';
import 'package:tutoring/features/quizzes/domain/entities/quiz_attempt.dart';
import 'package:tutoring/features/quizzes/domain/entities/quiz_question.dart';
import 'package:tutoring/features/quizzes/domain/entities/quiz_status.dart';
import 'package:tutoring/features/quizzes/domain/entities/study_quiz.dart';
import 'package:tutoring/features/quizzes/domain/repositories/quiz_attempt_repository.dart';
import 'package:tutoring/features/quizzes/domain/repositories/quiz_repository.dart';
import 'package:tutoring/features/reviews/data/review_data_providers.dart';
import 'package:tutoring/features/reviews/domain/repositories/review_repository.dart';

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
    reviewRepository: ref.watch(reviewRepositoryProvider),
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
    required this.isReviewSaved,
    required this.isReviewSaveFailed,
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
    isReviewSaved: false,
    isReviewSaveFailed: false,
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

  /// True once the current wrong answer is stored in the review list.
  final bool isReviewSaved;

  /// True when storing the current wrong answer failed (rules, network).
  final bool isReviewSaveFailed;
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
    bool? isReviewSaved,
    bool? isReviewSaveFailed,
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
    isReviewSaved: isReviewSaved ?? this.isReviewSaved,
    isReviewSaveFailed: isReviewSaveFailed ?? this.isReviewSaveFailed,
    errorMessage: clearError ? null : errorMessage ?? this.errorMessage,
  );
}

class QuizSessionController extends StateNotifier<QuizSessionState> {
  QuizSessionController({
    required this.quizRepository,
    required this.attemptRepository,
    required this.reviewRepository,
    required this.args,
  }) : super(QuizSessionState.initial()) {
    _load();
  }

  final QuizRepository quizRepository;
  final QuizAttemptRepository attemptRepository;
  final ReviewRepository reviewRepository;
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
      isReviewSaved: false,
      isReviewSaveFailed: false,
      clearError: true,
    );
    if (!answer.isCorrect) await _recordReview(question, answer.selectedAnswer);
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
      isReviewSaved: false,
      isReviewSaveFailed: false,
      clearSelectedAnswer: true,
      clearError: true,
    );
  }

  /// Wrong answers go to the learner's review list. A failure never blocks
  /// the quiz; it is only surfaced as a line in the feedback card.
  Future<void> _recordReview(QuizQuestion question, int selectedAnswer) async {
    final quiz = state.quiz;
    if (quiz == null) return;
    final relatedNoteId = question.relatedNoteId;
    final hasRelatedNote = relatedNoteId != null && relatedNoteId.isNotEmpty;
    try {
      await reviewRepository.recordWrongAnswer(
        userId: args.userId,
        classId: args.classId,
        quizId: args.quizId,
        questionId: question.id,
        noteId: hasRelatedNote ? relatedNoteId : args.noteId ?? quiz.noteId,
        blockId: hasRelatedNote ? question.relatedBlockId : null,
        topic: quiz.title,
        prompt: question.prompt,
        selectedOptionIndex: selectedAnswer,
      );
      if (!mounted || state.currentQuestion?.id != question.id) return;
      state = state.copyWith(isReviewSaved: true);
    } catch (_) {
      if (!mounted || state.currentQuestion?.id != question.id) return;
      state = state.copyWith(isReviewSaveFailed: true);
    }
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
