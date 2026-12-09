import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_speech.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_trigger.dart';
import 'package:tutoring/features/mascot/domain/mascot_lines.dart';
import 'package:tutoring/features/mascot/presentation/controllers/mascot_providers.dart';
import 'package:tutoring/features/mascot/presentation/controllers/mascot_talk_controller.dart';
import 'package:tutoring/features/mascot/presentation/services/mascot_prefs.dart';

/// The app's talk controller on a clock the test moves by hand. Remarks
/// are off: this file is about suggestions (remarks have
/// `mascot_remarks_test.dart`).
class _Rig {
  _Rig({bool hidden = false})
    : prefs = MemoryMascotPrefs(hidden: hidden, chatty: false) {
    container = ProviderContainer(
      overrides: [
        mascotClockProvider.overrideWithValue(() => now),
        mascotPrefsProvider.overrideWithValue(prefs),
      ],
    );
    addTearDown(container.dispose);
    talk = container.read(mascotTalkProvider.notifier);
  }

  final MemoryMascotPrefs prefs;
  late final ProviderContainer container;
  late final MascotTalkController talk;
  DateTime now = DateTime(2026, 12, 6, 14);

  MascotTalkState get state => container.read(mascotTalkProvider);
  String? get message => state.speech?.message;

  void pass({int minutes = 0, int seconds = 0}) =>
      now = now.add(Duration(minutes: minutes, seconds: seconds));

  /// Uses the app for [minutes] from now on, with an input every 30
  /// seconds.
  void use(int minutes) {
    talk.recordActivity();
    for (var step = 0; step < minutes * 2; step++) {
      pass(seconds: 30);
      talk.recordActivity();
    }
  }
}

void main() {
  test('starts on, or off when the user had turned it off', () {
    expect(_Rig().state.enabled, isTrue);
    expect(_Rig(hidden: true).state.enabled, isFalse);
    expect(_Rig().state.speech, isNull);
  });

  group('a finished quiz', () {
    test('is told at once when a mascot is on screen', () {
      final rig = _Rig()..talk.hostAttached();
      rig.talk.notifyFinished(MascotTrigger.quizFinished);

      final speech = rig.state.speech!;
      expect(speech.message, contains('퀴즈 끝'));
      expect(speech.message, contains('스트레칭 할래?'));
      expect(speech.actions.map((action) => action.reply), [
        MascotReply.accept,
        MascotReply.decline,
      ]);
      expect(speech.actions.first.primary, isTrue);
      expect(speech.offersStop, isTrue);
      expect(rig.state.reaction, MascotReaction.greet);
      expect(rig.state.reactionCount, 1);
    });

    test('a finished review has its own line', () {
      final rig = _Rig()..talk.hostAttached();
      rig.talk.notifyFinished(MascotTrigger.reviewFinished);
      expect(rig.message, contains('복습 끝'));
    });

    test('waits for a mascot to come on screen', () {
      final rig = _Rig();
      rig.talk.notifyFinished(MascotTrigger.quizFinished);
      expect(rig.state.speech, isNull);

      rig.pass(minutes: 9);
      rig.talk.hostAttached();
      expect(rig.message, contains('퀴즈 끝'));
    });

    test('is dropped when no mascot shows up within 10 minutes', () {
      final rig = _Rig();
      rig.talk.notifyFinished(MascotTrigger.quizFinished);
      rig.pass(minutes: 10);
      rig.talk.hostAttached();
      expect(rig.state.speech, isNull);
    });

    test('is not told twice', () {
      final rig = _Rig()..talk.hostAttached();
      rig.talk.notifyFinished(MascotTrigger.quizFinished);
      rig.talk.reply(MascotReply.decline);
      rig.pass(minutes: 11);
      rig.talk.recordActivity();
      expect(rig.state.speech, isNull);
    });
  });

  group('long use', () {
    test('is told after 25 minutes of use, with the minutes', () {
      final rig = _Rig()..talk.hostAttached();
      rig.use(24);
      expect(rig.state.speech, isNull);
      rig.use(1);

      final speech = rig.state.speech!;
      expect(speech.message, contains('25분째'));
      expect(speech.actions.last.label, MascotLines.laterLabel);
      expect(speech.offersStop, isTrue);
    });

    test('waits for a mascot and tells the real minutes', () {
      final rig = _Rig();
      rig.use(31);
      expect(rig.state.speech, isNull);

      rig.talk.hostAttached();
      expect(rig.message, contains('31분째'));
    });

    test('is not told to someone who left for a break meanwhile', () {
      final rig = _Rig();
      rig.use(26);
      rig.pass(minutes: 6);
      rig.talk.hostAttached();
      expect(rig.state.speech, isNull);
      rig.talk.recordActivity();
      expect(rig.state.speech, isNull);
    });

    test('does not count while the tab is covered', () {
      final rig = _Rig()..talk.hostAttached();
      rig.use(20);
      rig.talk.setVisible(false);
      rig.pass(minutes: 4);
      rig.talk.setVisible(true);
      rig.use(4);
      expect(rig.state.speech, isNull);
      rig.use(1);
      expect(rig.message, contains('25분째'));
    });

    test('starts again from zero once the mascot has spoken', () {
      final rig = _Rig()..talk.hostAttached();
      rig.use(25);
      rig.talk.reply(MascotReply.decline);

      rig.use(24);
      expect(rig.state.speech, isNull);
      rig.use(1);
      expect(rig.message, contains('25분째'));
    });

    test('inputs within the same second count once', () {
      final rig = _Rig()..talk.hostAttached();
      rig.talk.recordActivity();
      rig.talk.recordActivity();
      rig.pass(seconds: 2);
      rig.talk.recordActivity();
      expect(rig.talk.usage.used, const Duration(seconds: 2));
    });
  });

  group('after an invitation', () {
    test('the mascot stays quiet for 10 minutes', () {
      final rig = _Rig()..talk.hostAttached();
      rig.talk.notifyFinished(MascotTrigger.quizFinished);
      rig.talk.reply(MascotReply.decline);

      rig.pass(minutes: 9);
      rig.talk.notifyFinished(MascotTrigger.quizFinished);
      expect(rig.state.speech, isNull);

      rig.pass(minutes: 1);
      rig.talk.notifyFinished(MascotTrigger.reviewFinished);
      expect(rig.message, contains('복습 끝'));
    });

    test('a quiz invitation also restarts the long-use count', () {
      final rig = _Rig()..talk.hostAttached();
      rig.use(20);
      rig.talk.notifyFinished(MascotTrigger.quizFinished);
      rig.talk.reply(MascotReply.decline);

      rig.use(24);
      expect(rig.state.speech, isNull);
      rig.use(1);
      expect(rig.message, contains('25분째'));
    });
  });

  group('replies', () {
    test('할래 shows the stretch line and cheers', () {
      final rig = _Rig()..talk.hostAttached();
      rig.talk.notifyFinished(MascotTrigger.quizFinished);
      rig.talk.reply(MascotReply.accept);

      final speech = rig.state.speech!;
      expect(speech.message, MascotLines.stretching.message);
      expect(speech.actions.single.reply, MascotReply.done);
      expect(speech.offersStop, isFalse);
      expect(rig.state.reaction, MascotReaction.cheer);
      expect(rig.state.reactionCount, 2);
    });

    testWidgets('다 했어 praises, then the bubble closes by itself', (
      tester,
    ) async {
      final rig = _Rig()..talk.hostAttached();
      rig.talk.notifyFinished(MascotTrigger.quizFinished);
      rig.talk.reply(MascotReply.accept);
      rig.talk.reply(MascotReply.done);

      expect(rig.message, MascotLines.praise.message);
      expect(rig.state.speech!.actions, isEmpty);
      expect(rig.state.reaction, MascotReaction.praise);

      await tester.pump(
        MascotTalkController.praiseTime - const Duration(milliseconds: 1),
      );
      expect(rig.state.speech, isNotNull);
      await tester.pump(const Duration(milliseconds: 1));
      expect(rig.state.speech, isNull);
      expect(rig.state.reaction, MascotReaction.praise);
    });

    test('괜찮아 closes the bubble with a nod', () {
      final rig = _Rig()..talk.hostAttached();
      rig.talk.notifyFinished(MascotTrigger.quizFinished);
      rig.talk.reply(MascotReply.decline);
      expect(rig.state.speech, isNull);
      expect(rig.state.reaction, MascotReaction.nod);
      expect(rig.state.reactionCount, 2);
    });

    test('the close button does the same', () {
      final rig = _Rig()..talk.hostAttached();
      rig.talk.notifyFinished(MascotTrigger.quizFinished);
      rig.talk.close();
      expect(rig.state.speech, isNull);
      expect(rig.state.reaction, MascotReaction.nod);

      // Nothing to close: nothing happens.
      rig.talk.close();
      expect(rig.state.reactionCount, 2);
    });
  });

  group('tapping the mascot', () {
    test('greets and offers a stretch right now', () {
      final rig = _Rig()..talk.hostAttached();
      rig.talk.tapMascot();

      final speech = rig.state.speech!;
      expect(speech.message, MascotLines.greeting.message);
      expect(speech.actions.single.label, MascotLines.stretchNowLabel);
      expect(speech.offersStop, isFalse);
      expect(rig.state.reaction, MascotReaction.greet);
    });

    test('does nothing while it is already talking', () {
      final rig = _Rig()..talk.hostAttached();
      rig.talk.notifyFinished(MascotTrigger.quizFinished);
      rig.talk.tapMascot();
      expect(rig.message, contains('퀴즈 끝'));
      expect(rig.state.reactionCount, 1);
    });

    test('a stretch taken from the greeting starts the quiet time', () {
      final rig = _Rig()..talk.hostAttached();
      rig.use(24);
      rig.talk.tapMascot();
      rig.talk.reply(MascotReply.accept);
      expect(rig.message, MascotLines.stretching.message);
      rig.talk.close();

      rig.talk.notifyFinished(MascotTrigger.quizFinished);
      expect(rig.state.speech, isNull);
      // The long-use count started again as well.
      rig.use(24);
      expect(rig.state.speech, isNull);
    });
  });

  group('그만 보기', () {
    test('turns the mascot off and remembers it', () {
      final rig = _Rig()..talk.hostAttached();
      rig.talk.notifyFinished(MascotTrigger.quizFinished);
      rig.talk.stopShowing();

      expect(rig.state.enabled, isFalse);
      expect(rig.state.speech, isNull);
      expect(rig.prefs.hidden, isTrue);
    });

    test('nothing is told while it is off', () {
      final rig = _Rig(hidden: true)..talk.hostAttached();
      rig.talk.notifyFinished(MascotTrigger.quizFinished);
      rig.use(26);
      rig.talk.tapMascot();
      expect(rig.state.speech, isNull);
    });

    test('turning it on again forgets what happened while it was off', () {
      final rig = _Rig()..talk.hostAttached();
      rig.talk.stopShowing();
      rig.talk.notifyFinished(MascotTrigger.quizFinished);
      rig.talk.setEnabled(true);

      expect(rig.state.enabled, isTrue);
      expect(rig.prefs.hidden, isFalse);
      rig.talk.recordActivity();
      expect(rig.state.speech, isNull);
    });
  });

  test('the bubble closes when the last mascot leaves the screen', () {
    final rig = _Rig()..talk.hostAttached();
    rig.talk.hostAttached();
    rig.talk.notifyFinished(MascotTrigger.quizFinished);

    rig.talk.hostDetached();
    expect(rig.state.speech, isNotNull);
    rig.talk.hostDetached();
    expect(rig.state.speech, isNull);
    // It left without an answer: no nod.
    expect(rig.state.reaction, MascotReaction.greet);
  });

  test('signing out forgets the usage and the quiet time', () {
    final rig = _Rig()..talk.hostAttached();
    rig.use(25);
    expect(rig.state.speech, isNotNull);
    rig.talk.signedOut();
    expect(rig.state.speech, isNull);
    expect(rig.talk.usage.used, Duration.zero);

    rig.pass(minutes: 1);
    rig.talk.notifyFinished(MascotTrigger.quizFinished);
    expect(rig.message, contains('퀴즈 끝'));
  });

  test('calls after dispose are ignored', () {
    final rig = _Rig()..talk.hostAttached();
    rig.container.dispose();
    rig.talk
      ..recordActivity()
      ..setVisible(false)
      ..notifyFinished(MascotTrigger.quizFinished)
      ..hostAttached()
      ..hostDetached()
      ..tapMascot()
      ..reply(MascotReply.accept)
      ..close()
      ..setEnabled(false)
      ..signedOut();
  });

  test('no line claims a benefit without a note for its source', () {
    final speeches = [
      for (final trigger in MascotTrigger.values)
        MascotLines.invitation(trigger, usedMinutes: 25),
      MascotLines.greeting,
      MascotLines.stretching,
      MascotLines.praise,
    ];
    for (final speech in speeches) {
      expect(speech.message, isNot(contains('좋대')));
      expect(speech.message, isNot(contains('효과')));
      expect(speech.note, isNull);
      expect(speech.actions.length, lessThanOrEqualTo(2));
    }
  });
}
