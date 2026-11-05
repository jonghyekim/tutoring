import 'package:flutter/material.dart';
import 'package:tutoring/core/theme/app_colors.dart';
import 'package:tutoring/features/quizzes/domain/entities/quiz_question.dart';

class QuizQuestionCard extends StatelessWidget {
  const QuizQuestionCard({
    super.key,
    required this.question,
    required this.selectedAnswer,
    required this.isAnswerChecked,
    required this.isSubmitting,
    required this.isResultSaved,
    required this.onSelectAnswer,
    required this.onCheckAnswer,
    required this.onNext,
    required this.nextLabel,
    this.onRelatedNote,
    this.showQuestionLabel = true,
  });

  final QuizQuestion question;
  final int? selectedAnswer;
  final bool isAnswerChecked;
  final bool isSubmitting;
  final bool isResultSaved;
  final ValueChanged<int> onSelectAnswer;
  final VoidCallback onCheckAnswer;
  final VoidCallback onNext;
  final String nextLabel;
  final VoidCallback? onRelatedNote;
  final bool showQuestionLabel;

  bool get _isCorrect => selectedAnswer == question.correctOptionIndex;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (showQuestionLabel) ...[
        const Text(
          'QUESTION',
          style: TextStyle(
            color: AppColors.coralDark,
            fontSize: 11,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.2,
          ),
        ),
        const SizedBox(height: 10),
      ],
      Text(
        question.prompt,
        style: const TextStyle(
          color: AppColors.homeInk,
          fontSize: 22,
          height: 1.45,
          fontWeight: FontWeight.w800,
        ),
      ),
      const SizedBox(height: 22),
      for (var index = 0; index < question.options.length; index++)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _AnswerOption(
            label: question.options[index],
            selected: selectedAnswer == index,
            isAnswerChecked: isAnswerChecked,
            isCorrectAnswer: question.correctOptionIndex == index,
            onTap: isAnswerChecked ? null : () => onSelectAnswer(index),
          ),
        ),
      const SizedBox(height: 12),
      if (!isAnswerChecked)
        FilledButton(
          onPressed: selectedAnswer == null ? null : onCheckAnswer,
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
          ),
          child: const Text('정답 확인'),
        )
      else ...[
        _Feedback(
          correct: _isCorrect,
          selectedLabel: selectedAnswer == null
              ? ''
              : question.options[selectedAnswer!],
          correctLabel: question.options[question.correctOptionIndex],
          explanation: question.explanation,
        ),
        const SizedBox(height: 14),
        if (!_isCorrect && onRelatedNote != null)
          OutlinedButton.icon(
            onPressed: onRelatedNote,
            icon: const Icon(Icons.menu_book_outlined),
            label: const Text('관련 노트 보기'),
          ),
        if (!_isCorrect && onRelatedNote != null) const SizedBox(height: 8),
        FilledButton(
          onPressed: isSubmitting || isResultSaved ? null : onNext,
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
          ),
          child: isSubmitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(isResultSaved ? '저장됨' : nextLabel),
        ),
      ],
    ],
  );
}

class _AnswerOption extends StatelessWidget {
  const _AnswerOption({
    required this.label,
    required this.selected,
    required this.isAnswerChecked,
    required this.isCorrectAnswer,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool isAnswerChecked;
  final bool isCorrectAnswer;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final correct = isAnswerChecked && isCorrectAnswer;
    final wrong = isAnswerChecked && selected && !isCorrectAnswer;
    final background = correct
        ? AppColors.sage
        : wrong
            ? AppColors.coralSoft
            : selected
                ? AppColors.noteHighlight
                : Colors.white;
    final border = correct
        ? AppColors.sageDark
        : wrong || selected
            ? AppColors.coral
            : AppColors.border;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Ink(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: background,
          border: Border.all(color: border),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(
              correct
                  ? Icons.check_circle_outline
                  : wrong
                      ? Icons.cancel_outlined
                      : selected
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
              color: correct
                  ? AppColors.sageDark
                  : wrong || selected
                      ? AppColors.coralDark
                      : AppColors.textFaint,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 15,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Feedback extends StatelessWidget {
  const _Feedback({
    required this.correct,
    required this.selectedLabel,
    required this.correctLabel,
    required this.explanation,
  });

  final bool correct;
  final String selectedLabel;
  final String correctLabel;
  final String explanation;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: correct ? AppColors.sage : AppColors.coralSoft,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          correct ? '잘했어요!' : '다시 확인해볼까요?',
          style: TextStyle(
            color: correct ? AppColors.sageDark : AppColors.homeBrown,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        if (correct)
          const Text('정답입니다.')
        else ...[
          Text('내 답  ·  $selectedLabel'),
          const SizedBox(height: 5),
          Text(
            '정답  ·  $correctLabel',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ],
        const SizedBox(height: 15),
        const Text('해설', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 5),
        Text(explanation, style: const TextStyle(height: 1.55)),
      ],
    ),
  );
}
