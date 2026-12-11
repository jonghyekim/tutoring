import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tutoring/core/theme/app_theme.dart';
import 'package:tutoring/core/theme/app_tokens.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_exercise.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_moment.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_speech.dart';
import 'package:tutoring/features/mascot/domain/mascot_lines.dart';
import 'package:tutoring/features/mascot/presentation/widgets/mascot_bubble.dart';
import 'package:tutoring/features/mascot/presentation/widgets/mascot_corner.dart';

import 'helpers/screen_sizes.dart';

/// Every list of remarks a moment can lead to.
Iterable<List<MascotSpeech>> _everyChoice() sync* {
  for (final moment in MascotMoment.values) {
    for (final audience in MascotAudience.values) {
      for (final night in [false, true]) {
        for (final deadline in MascotDeadline.values) {
          for (final due in MascotDue.values) {
            yield MascotLines.remarks(
              moment,
              audience: audience,
              night: night,
              deadline: deadline,
              due: due,
            );
          }
        }
      }
    }
  }
}

void main() {
  final remarks = [for (final list in MascotLines.remarkLists) ...list];

  test('every line has an id of its own', () {
    final ids = [for (final line in MascotLines.all) line.id];
    expect(ids, everyElement(isNotNull));
    expect(ids.toSet(), hasLength(ids.length));
    // Lower-case words joined by "_" and ".", usable as a file name.
    final shape = RegExp(r'^[a-z]+(_[a-z]+)*(\.([a-z]+(_[a-z]+)*|[0-9]+))?$');
    for (final id in ids) {
      expect(shape.hasMatch(id!), isTrue, reason: id);
    }
  });

  test('the ids that voice files are stored under have not changed', () {
    // Changing or reusing one of these orphans a recorded voice. Add new
    // ids at will; do not edit this list to make the test pass.
    //
    // 'stretching' ("기지개 한 번 쭉 켜고 와") was taken out on 2026-12-10,
    // before any voice was recorded: the exercise guides replaced that
    // line. Do not use the id again.
    expect(
      {for (final line in MascotLines.all) line.id},
      {
        'invite.quiz', 'invite.review', 'invite.long_use', //
        'greeting', 'praise',
        'exercise.jumping_jacks', 'exercise.big_stretch',
        'exercise.neck_tilt', 'exercise.head_turn', 'exercise.shrug',
        'exercise.arm_circles', 'exercise.side_bend', 'exercise.twist',
        'exercise.eye_squeeze', 'exercise.cheek_puff',
        'welcome.1', 'welcome.2', 'welcome.3',
        'welcome_tutor.1', 'welcome_tutor.2',
        'welcome_night.1', 'welcome_night.2',
        'home_return.1', 'home_return.2', 'home_return.3',
        'due_today.1', 'due_today.2', 'due_tomorrow.1', 'due_tomorrow.2',
        'idle.1', 'idle.2', 'idle.3', 'idle.4', 'idle.5',
        'quiz_start.1', 'quiz_start.2', 'quiz_start.3',
        'due_quiz_later.1', 'due_quiz_later.2',
        'due_quiz_today.1', 'due_quiz_today.2',
        'due_quiz_overdue.1', 'due_quiz_overdue.2',
        'review_start.1', 'review_start.2', 'review_start.3',
        'quiz_done.1', 'quiz_done.2', 'review_done.1', 'review_done.2',
        'note_open.1', 'note_open.2', 'note_open.3',
        'video_open.1', 'video_open.2',
      },
    );
  });

  test('remarks are remarks, suggestions are not', () {
    expect(remarks, everyElement(predicate<MascotSpeech>((l) => l.isRemark)));
    for (final line in remarks) {
      expect(line.actions, isEmpty, reason: line.id);
      expect(line.offersStop, isFalse, reason: line.id);
    }
    expect(MascotLines.greeting.isRemark, isFalse);
    expect(MascotLines.praise.isRemark, isFalse);
  });

  test('every exercise has a guide: its name, what to do, two buttons', () {
    final guides = [
      for (final exercise in MascotExercise.values)
        MascotLines.exercise(exercise),
    ];
    expect({for (final guide in guides) guide.message}, hasLength(10));
    for (final exercise in MascotExercise.values) {
      final guide = MascotLines.exercise(exercise);
      expect(guide.isRemark, isFalse, reason: exercise.name);
      expect(guide.title, exercise.label);
      final lines = guide.message.split('\n');
      expect(lines, hasLength(2), reason: exercise.name);
      expect(lines.first, MascotLines.followMe);
      expect(lines.last.length, lessThanOrEqualTo(16), reason: lines.last);
      // One line beside the bigger mascot on a phone (seen in a browser:
      // 12 letters leave one syllable on a line of its own).
      final letters = RegExp(r'[가-힣A-Za-z0-9]').allMatches(lines.last);
      expect(letters.length, lessThanOrEqualTo(11), reason: lines.last);
      expect(guide.actions.map((action) => action.reply), [
        MascotReply.done,
        MascotReply.another,
      ]);
      expect(guide.offersStop, isFalse);
    }
  });

  test('every moment has at least two lines to choose from, all listed', () {
    final listed = MascotLines.remarkLists.toSet();
    for (final choice in _everyChoice()) {
      expect(choice.length, greaterThanOrEqualTo(2));
      expect(listed, contains(choice));
    }
    // And no list is left that no moment leads to.
    expect(_everyChoice().toSet(), listed);
  });

  test('the welcome depends on who comes in and when', () {
    List<MascotSpeech> welcome(MascotAudience audience, {bool night = false}) =>
        MascotLines.remarks(
          MascotMoment.welcome,
          audience: audience,
          night: night,
        );
    expect(welcome(MascotAudience.student), MascotLines.welcome);
    expect(welcome(MascotAudience.tutor), MascotLines.welcomeTutor);
    expect(
      welcome(MascotAudience.tutor, night: true),
      MascotLines.welcomeNight,
    );
  });

  test('a quiz with a deadline is started with its own lines', () {
    List<MascotSpeech> start(MascotDue due) =>
        MascotLines.remarks(MascotMoment.quizStart, due: due);
    expect(start(MascotDue.none), MascotLines.quizStart);
    expect(start(MascotDue.later), MascotLines.dueQuizLater);
    expect(start(MascotDue.today), MascotLines.dueQuizToday);
    expect(start(MascotDue.overdue), MascotLines.dueQuizOverdue);
  });

  test('only a move with a checked source says what it is good for', () {
    // Such a claim needs a source that was read first, and goes in the note
    // together with that source. Add an id here only with its source in
    // MascotLines.exerciseNote.
    const sourced = {
      'exercise.jumping_jacks',
      'exercise.neck_tilt',
      'exercise.eye_squeeze',
    };
    for (final line in MascotLines.all) {
      for (final claim in ['좋대', '효과', '도움이 ', '예방', '풀린대']) {
        expect(line.message.contains(claim), isFalse, reason: line.id);
      }
      final note = line.note;
      if (!sourced.contains(line.id)) {
        expect(note, isNull, reason: line.id);
        continue;
      }
      // The note ends with where the claim comes from.
      expect(note, matches(RegExp(r'\. \([^()]+\)$')), reason: line.id);
    }
  });

  testWidgets('every exercise guide fits beside the bigger mascot on a phone', (
    tester,
  ) async {
    tester.setScreenSize(TestScreenSizes.phone);
    final room =
        TestScreenSizes.phone.width -
        MascotCorner.margin * 2 -
        MascotCorner.exerciseSizeFor(ScreenType.mobile).width;
    for (final exercise in MascotExercise.values) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomLeft,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: room),
                child: MascotBubble(
                  speech: MascotLines.exercise(exercise),
                  // The longest the count gets.
                  progress:
                      '${exercise.reps} / ${exercise.reps} '
                      '${MascotCorner.finishedLabel}',
                  progressHint: exercise.amount,
                  onReply: (_) {},
                  onClose: () {},
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull, reason: exercise.name);
      final bubble = tester.getRect(find.byType(MascotBubble));
      expect(bubble.width, lessThanOrEqualTo(room + 0.01));
      // It leaves the top bar and some of the page in view.
      expect(bubble.height, lessThan(360), reason: exercise.name);
    }
  });

  testWidgets('every remark fits the phone bubble in two lines', (
    tester,
  ) async {
    tester.setScreenSize(TestScreenSizes.phone);
    // Beside the mascot on a 390 wide phone. The test font is wider than
    // the real one (every letter and space a full square), so a line that
    // fits here fits on a phone.
    final room =
        TestScreenSizes.phone.width -
        MascotCorner.margin * 2 -
        MascotCorner.sizeFor(ScreenType.mobile).width;
    for (final line in remarks) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomLeft,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: room),
                child: MascotBubble(
                  speech: line,
                  onReply: (_) {},
                  onClose: () {},
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull, reason: line.id);
      // One line of the bubble's text is 14.5 x 1.45 tall.
      final lines = tester.getSize(find.text(line.message)).height / 21.025;
      expect(lines, lessThan(2.1), reason: '${line.id}: ${line.message}');
    }
  });
}
