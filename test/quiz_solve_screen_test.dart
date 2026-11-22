import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tutoring/features/quizzes/presentation/screens/quiz_solve_screen.dart';
import 'package:tutoring/features/quizzes/presentation/widgets/explanation_text.dart';

import 'helpers/fake_repositories.dart';
import 'helpers/screen_sizes.dart';

void main() {
  Widget app({FakeReviewRepository? reviews}) => buildSignedInApp(
    home: const QuizSolveScreen(classId: 'class-1', quizId: 'quiz-1'),
    user: tuteeUser,
    reviews: reviews,
  );

  for (final size in TestScreenSizes.all) {
    testWidgets(
      'wrong answer shows feedback and fits at ${size.width.toInt()}',
      (tester) async {
        final reviews = FakeReviewRepository();
        await tester.pumpAtSize(app(reviews: reviews), size);
        expect(find.text('QUESTION 1'), findsOneWidget);
        expect(find.text('1 / 3'), findsOneWidget);

        await tester.tap(find.text('data[key]'));
        await tester.pump();
        await tester.tap(find.text('정답 확인'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.text('한 번 더 확인해볼까요?'), findsOneWidget);
        expect(find.text('내 답'), findsOneWidget);
        expect(find.text('정답'), findsOneWidget);
        expect(find.text('복습 목록에 자동으로 추가했어요.'), findsOneWidget);
        expect(find.byType(ExplanationCodeCard), findsOneWidget);
        expect(find.textContaining('관련 학습: Week 3'), findsOneWidget);
        expect(find.text('다음 문제'), findsOneWidget);
        expect(reviews.items, hasLength(1));
        if (size.width < 600) {
          expect(find.text('오답 노트'), findsNothing);
          expect(find.byTooltip('오답 노트'), findsOneWidget);
        } else {
          expect(find.text('오답 노트'), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('number keys select an option and Enter checks, then advances', (
    tester,
  ) async {
    await tester.pumpAtSize(app(), TestScreenSizes.desktop);

    await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('잘했어요!'), findsOneWidget);
    expect(find.text('복습 목록에 자동으로 추가했어요.'), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(find.text('QUESTION 2'), findsOneWidget);
    expect(find.text('2 / 3'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('parseExplanation splits paragraphs and fenced code', () {
    final segments = parseExplanation(
      '앞 문장 `a` 입니다.\n```python\nx = 1\n```\n뒤 문장',
    );
    expect(segments, hasLength(3));
    expect((segments[0] as ExplanationParagraph).text, '앞 문장 `a` 입니다.');
    final code = segments[1] as ExplanationCode;
    expect(code.language, 'python');
    expect(code.code, 'x = 1');
    expect((segments[2] as ExplanationParagraph).text, '뒤 문장');
    expect(parseExplanation('그냥 글'), hasLength(1));
  });

  testWidgets('perfect score shoots confetti and shows perfect celebration', (
    tester,
  ) async {
    await tester.pumpAtSize(app(), TestScreenSizes.desktop);

    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('data.get(key)'));
      await tester.pump();
      await tester.tap(find.text('정답 확인'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text(i == 2 ? '퀴즈 완료' : '다음 문제'));
      await tester.pump();
    }

    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('만점 달성!'), findsOneWidget);
    expect(find.text('완벽해요! 만점이에요!'), findsOneWidget);
    expect(find.text('3문제를 모두 정확히 이해했어요.'), findsOneWidget);

    final canvasFinder = find.byKey(const ValueKey<String>('confetti_canvas'));
    expect(canvasFinder, findsOneWidget);
    expect(tester.getSize(canvasFinder), TestScreenSizes.desktop);

    await tester.pumpAndSettle();
    expect(canvasFinder, findsNothing);

    // Tapping the trophy icon replays the full-screen confetti burst.
    await tester.tap(find.byIcon(Icons.emoji_events_rounded));
    await tester.pump(const Duration(milliseconds: 100));
    expect(canvasFinder, findsOneWidget);
    expect(tester.getSize(canvasFinder), TestScreenSizes.desktop);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('non-perfect score completes without confetti', (tester) async {
    await tester.pumpAtSize(app(), TestScreenSizes.phone);

    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text(i == 0 ? 'data[key]' : 'data.get(key)'));
      await tester.pump();
      await tester.tap(find.text('정답 확인'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text(i == 2 ? '퀴즈 완료' : '다음 문제'));
      await tester.pump();
    }

    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('퀴즈를 완료했어요.'), findsOneWidget);
    expect(find.text('3문제 중 2문제를 이해했어요.'), findsOneWidget);
    expect(find.text('만점 달성!'), findsNothing);
    expect(find.byKey(const ValueKey<String>('confetti_canvas')), findsNothing);
    expect(find.byKey(const ValueKey<String>('rain_canvas')), findsNothing);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('missing half or more shows full-screen rain and retry message', (
    tester,
  ) async {
    await tester.pumpAtSize(app(), TestScreenSizes.desktop);

    // Miss 2 of 3 questions (>= 50% wrong).
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text(i == 0 ? 'data.get(key)' : 'data[key]'));
      await tester.pump();
      await tester.tap(find.text('정답 확인'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text(i == 2 ? '퀴즈 완료' : '다음 문제'));
      await tester.pump();
    }

    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('복습이 필요해요'), findsOneWidget);
    expect(find.text('조금 아쉬워요! 다시 도전해볼까요?'), findsOneWidget);
    expect(find.text('오답 노트 보러가기'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('confetti_canvas')), findsNothing);

    final rainFinder = find.byKey(const ValueKey<String>('rain_canvas'));
    expect(rainFinder, findsOneWidget);
    expect(tester.getSize(rainFinder), TestScreenSizes.desktop);

    await tester.pumpAndSettle();
    expect(rainFinder, findsNothing);

    // Tapping the cloud icon replays the full-screen rain animation.
    await tester.tap(find.byIcon(Icons.cloudy_snowing));
    await tester.pump(const Duration(milliseconds: 100));
    expect(rainFinder, findsOneWidget);
    expect(tester.getSize(rainFinder), TestScreenSizes.desktop);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
