import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_moment.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_speech.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_trigger.dart';
import 'package:tutoring/features/mascot/presentation/controllers/mascot_providers.dart';
import 'package:tutoring/features/mascot/presentation/controllers/mascot_talk_controller.dart';
import 'package:tutoring/features/mascot/presentation/services/mascot_prefs.dart';

/// The app's talk controller with remarks on, on a clock the test moves by
/// hand. It says the first line it may unless the test changes [roll].
///
/// A remark closes itself on a timer. These tests do not wait for it: they
/// close a remark with [tap], and the timer is cancelled with the
/// controller.
class _Rig {
  _Rig({bool chatty = true, bool hidden = false, DateTime? start})
    : prefs = MemoryMascotPrefs(chatty: chatty, hidden: hidden),
      now = start ?? DateTime(2026, 12, 7, 14) {
    container = ProviderContainer(
      overrides: [
        mascotClockProvider.overrideWithValue(() => now),
        mascotPrefsProvider.overrideWithValue(prefs),
        mascotRollProvider.overrideWithValue((count) => roll(count)),
      ],
    );
    addTearDown(container.dispose);
    talk = container.read(mascotTalkProvider.notifier);
  }

  final MemoryMascotPrefs prefs;
  late final ProviderContainer container;
  late final MascotTalkController talk;
  DateTime now;
  int Function(int count) roll = (_) => 0;

  MascotTalkState get state => container.read(mascotTalkProvider);

  /// Id of the line in the bubble, or null when it is closed.
  String? get line => state.speech?.id;

  void pass({int minutes = 0, int seconds = 0}) =>
      now = now.add(Duration(minutes: minutes, seconds: seconds));

  /// Home shows, with its mascot.
  void openHome({MascotAudience? audience = MascotAudience.student}) =>
      talk
        ..setAudience(audience)
        ..hostAttached(home: true);

  void leaveHome() => talk.hostDetached(home: true);

  /// Home shows and the welcome has been said and closed.
  void welcomed() {
    openHome();
    expect(line, startsWith('welcome'));
    tap();
  }

  /// A screen where the mascot only comes out opens and asks for [moment].
  void openPeek(MascotMoment moment, {MascotDue due = MascotDue.none}) =>
      talk
        ..peekAttached()
        ..peekAsks(moment, due: due);

  /// The learner taps the mascot (which closes a remark).
  void tap() => talk.tapMascot();

  /// The learner does something.
  void act() => talk.recordActivity();

  /// Uses the app for [minutes] from now on, with an input every 30
  /// seconds.
  void use(int minutes) {
    act();
    for (var step = 0; step < minutes * 2; step++) {
      pass(seconds: 30);
      act();
    }
  }

  /// A stretch is suggested and declined, which starts the 10 quiet
  /// minutes.
  void suggestAndDecline() {
    talk.notifyFinished(MascotTrigger.quizFinished);
    expect(line, 'invite.quiz');
    talk.reply(MascotReply.decline);
  }
}

void main() {
  group('welcome', () {
    test('is said when home shows, as a remark with a wave', () {
      final rig = _Rig()..openHome();

      expect(rig.line, 'welcome.1');
      expect(rig.state.isRemark, isTrue);
      expect(rig.state.moment, MascotMoment.welcome);
      expect(rig.state.speech!.actions, isEmpty);
      expect(rig.state.reaction, MascotReaction.greet);
      expect(rig.state.reactionCount, 1);
    });

    test('waits until it is known who came in', () {
      final rig = _Rig()..openHome(audience: null);
      expect(rig.line, isNull);
      rig.act();
      expect(rig.line, isNull);

      rig.talk.setAudience(MascotAudience.tutor);
      expect(rig.line, 'welcome_tutor.1');
    });

    test('is a different one from 22:00 until 05:00', () {
      String? at(int hour, int minute) =>
          (_Rig(start: DateTime(2026, 12, 7, hour, minute))..openHome()).line;
      expect(at(21, 59), 'welcome.1');
      expect(at(22, 0), 'welcome_night.1');
      expect(at(4, 59), 'welcome_night.1');
      expect(at(5, 0), 'welcome.1');
    });

    test('is said once a visit, and again to whoever signs in next', () {
      final rig = _Rig()..welcomed();
      rig
        ..leaveHome()
        ..pass(minutes: 30)
        ..openHome();
      expect(rig.line, isNot(startsWith('welcome')));

      rig
        ..tap()
        ..leaveHome();
      rig.talk.signedOut();
      rig.openHome(audience: MascotAudience.tutor);
      expect(rig.line, 'welcome_tutor.1');
    });

    test('is not made up for when a suggestion took its place', () {
      final rig = _Rig()..use(26);
      rig.openHome();
      expect(rig.line, 'invite.long_use');

      rig.talk.reply(MascotReply.decline);
      rig
        ..pass(seconds: 30)
        ..act();
      expect(rig.line, isNull);
    });

    test('is not said with remarks off, or with the mascot hidden', () {
      expect((_Rig(chatty: false)..openHome()).line, isNull);
      expect((_Rig(hidden: true)..openHome()).line, isNull);
    });
  });

  group('back on home', () {
    test('gets a word', () {
      final rig = _Rig()..welcomed();
      rig
        ..leaveHome()
        ..pass(minutes: 5)
        ..openHome();
      expect(rig.line, 'home_return.1');
      expect(rig.state.moment, MascotMoment.homeReturn);
    });

    test('but not twice within 10 minutes, and then another line', () {
      final rig = _Rig()..welcomed();
      rig
        ..leaveHome()
        ..pass(minutes: 5)
        ..openHome()
        ..tap()
        ..leaveHome()
        ..pass(minutes: 9)
        ..openHome();
      expect(rig.line, isNull);

      rig
        ..leaveHome()
        ..pass(minutes: 1)
        ..openHome();
      expect(rig.line, 'home_return.2');
    });

    test('nor within a minute of the last thing the mascot said, and it is '
        'not said late', () {
      final rig = _Rig()..welcomed();
      rig
        ..leaveHome()
        ..pass(seconds: 30)
        ..openHome();
      expect(rig.line, isNull);

      rig
        ..pass(seconds: 40)
        ..act();
      expect(rig.line, isNull);
    });
  });

  group('a deadline', () {
    test('of today is mentioned a minute after the welcome', () {
      final rig = _Rig()..openHome();
      rig.talk.setDeadline(MascotDeadline.today);
      expect(rig.line, 'welcome.1');

      rig
        ..tap()
        ..pass(seconds: 59)
        ..act();
      expect(rig.line, isNull);
      rig
        ..pass(seconds: 1)
        ..act();
      expect(rig.line, 'due_today.1');
      expect(rig.state.moment, MascotMoment.deadline);
      expect(rig.state.reaction, MascotReaction.nod);
    });

    test('of tomorrow has its own line', () {
      final rig = _Rig()..welcomed();
      rig.pass(minutes: 2);
      rig.talk.setDeadline(MascotDeadline.tomorrow);
      expect(rig.line, 'due_tomorrow.1');
    });

    test('is mentioned once a visit', () {
      final rig = _Rig()..welcomed();
      rig.pass(minutes: 2);
      rig.talk.setDeadline(MascotDeadline.today);
      rig
        ..tap()
        ..leaveHome()
        ..pass(minutes: 30)
        ..openHome();
      expect(rig.line, 'home_return.1');
    });

    test('comes before "back again"', () {
      final rig = _Rig()..welcomed();
      rig
        ..leaveHome()
        ..pass(minutes: 5);
      rig.talk.setDeadline(MascotDeadline.today);
      expect(rig.line, isNull);

      rig.openHome();
      expect(rig.line, 'due_today.1');
    });

    test('is only mentioned on home', () {
      final rig = _Rig()..talk.hostAttached();
      rig.talk.setDeadline(MascotDeadline.today);
      rig
        ..pass(minutes: 5)
        ..act();
      expect(rig.line, isNull);
    });
  });

  group('talking to itself', () {
    test('starts after two minutes on home, when the learner moves', () {
      final rig = _Rig()..welcomed();
      rig
        ..pass(minutes: 1, seconds: 59)
        ..act();
      expect(rig.line, isNull);

      rig
        ..pass(seconds: 1)
        ..act();
      expect(rig.line, 'idle.1');
      expect(rig.state.moment, MascotMoment.idle);
    });

    test('never while nobody does anything', () {
      final rig = _Rig()..welcomed();
      rig.pass(minutes: 30);
      // Something the screen learns, not something the learner does.
      rig.talk.setAudience(MascotAudience.tutor);
      expect(rig.line, isNull);
    });

    test('rests five minutes and then says something else', () {
      final rig = _Rig()..welcomed();
      rig
        ..pass(minutes: 2)
        ..act()
        ..tap()
        ..pass(minutes: 4, seconds: 59)
        ..act();
      expect(rig.line, isNull);

      rig
        ..pass(seconds: 1)
        ..act();
      expect(rig.line, 'idle.2');
    });

    test('counts the two minutes again after coming back', () {
      final rig = _Rig()..welcomed();
      rig
        ..pass(minutes: 3)
        ..leaveHome()
        ..pass(seconds: 20)
        ..openHome();
      expect(rig.line, 'home_return.1');

      rig
        ..tap()
        ..pass(minutes: 1, seconds: 59)
        ..act();
      expect(rig.line, isNull);
      rig
        ..pass(seconds: 1)
        ..act();
      expect(rig.line, 'idle.1');
    });

    test('happens only on home', () {
      final rig = _Rig()..talk.hostAttached();
      rig
        ..pass(minutes: 5)
        ..act();
      expect(rig.line, isNull);
    });
  });

  group('where the mascot only comes out', () {
    test('the start of a quiz is cheered', () {
      final rig = _Rig()..openPeek(MascotMoment.quizStart);

      expect(rig.line, 'quiz_start.1');
      expect(rig.state.moment, MascotMoment.quizStart);
      expect(rig.state.isRemark, isTrue);
      expect(rig.state.reaction, MascotReaction.cheer);
    });

    test('a quiz with a deadline has lines of its own', () {
      String? start(MascotDue due) =>
          (_Rig()..openPeek(MascotMoment.quizStart, due: due)).line;
      expect(start(MascotDue.later), 'due_quiz_later.1');
      expect(start(MascotDue.today), 'due_quiz_today.1');
      expect(start(MascotDue.overdue), 'due_quiz_overdue.1');
    });

    test('a review, a note and a video get theirs', () {
      expect((_Rig()..openPeek(MascotMoment.reviewStart)).line, 'review_start.1');
      expect((_Rig()..openPeek(MascotMoment.noteOpened)).line, 'note_open.1');
      expect((_Rig()..openPeek(MascotMoment.videoOpened)).line, 'video_open.1');
    });

    test('the next quiz is cheered again, with another line', () {
      final rig = _Rig()..openPeek(MascotMoment.quizStart);
      rig
        ..tap()
        ..talk.peekDetached()
        ..pass(seconds: 10)
        ..openPeek(MascotMoment.quizStart);
      expect(rig.line, 'quiz_start.2');
    });

    test('but not within 10 seconds of the last thing the mascot said', () {
      final rig = _Rig()..openPeek(MascotMoment.quizStart);
      rig
        ..tap()
        ..talk.peekDetached()
        ..pass(seconds: 9)
        ..openPeek(MascotMoment.quizStart);
      expect(rig.line, isNull);
    });

    test('a note is remarked on once in 10 minutes', () {
      final rig = _Rig()..openPeek(MascotMoment.noteOpened);
      rig
        ..tap()
        ..talk.peekDetached()
        ..pass(minutes: 9)
        ..openPeek(MascotMoment.noteOpened);
      expect(rig.line, isNull);

      rig
        ..talk.peekDetached()
        ..pass(minutes: 1)
        ..openPeek(MascotMoment.noteOpened);
      expect(rig.line, 'note_open.2');
    });

    test('it waits for the mascot of the screen before to leave', () {
      final rig = _Rig()..welcomed();
      rig
        ..pass(seconds: 30)
        ..openPeek(MascotMoment.noteOpened);
      expect(rig.line, isNull);
      // Meanwhile the mascot on home says nothing new either.
      rig
        ..pass(minutes: 3)
        ..act();
      expect(rig.line, isNull);

      rig.leaveHome();
      expect(rig.line, 'note_open.1');
    });

    test('a remark that loses its turn to an open bubble is dropped', () {
      final rig = _Rig()..openHome();
      expect(rig.line, 'welcome.1');
      rig.openPeek(MascotMoment.noteOpened);
      expect(rig.line, 'welcome.1');

      // Home leaves and takes its bubble along.
      rig.leaveHome();
      expect(rig.line, isNull);
      rig
        ..pass(minutes: 1)
        ..act();
      expect(rig.line, isNull);
    });

    test('its remark closes with its screen', () {
      final rig = _Rig()..openPeek(MascotMoment.quizStart);
      rig.talk.peekDetached();
      expect(rig.line, isNull);
    });

    test('a standing mascot that comes and goes does not close it', () {
      final rig = _Rig()..openPeek(MascotMoment.quizStart);
      rig.talk
        ..hostAttached()
        ..hostDetached();
      expect(rig.line, 'quiz_start.1');
    });

    test('nothing is asked without such a screen, or with remarks off', () {
      final rig = _Rig()..talk.peekAsks(MascotMoment.quizStart);
      expect(rig.line, isNull);

      final quiet = _Rig(chatty: false)..openPeek(MascotMoment.quizStart);
      expect(quiet.line, isNull);
      // Turning remarks on later does not bring the old request back.
      quiet.talk.setChatty(true);
      quiet.act();
      expect(quiet.line, isNull);
    });

    test('no stretch is suggested there, however long the learner has been '
        'at it', () {
      final rig = _Rig()..use(26);
      rig.openPeek(MascotMoment.quizStart);
      expect(rig.line, 'quiz_start.1');
      rig
        ..tap()
        ..pass(seconds: 30)
        ..act();
      expect(rig.line, isNull);

      // On the result screen, where the mascot stands, it is.
      rig.talk
        ..peekDetached()
        ..hostAttached();
      expect(rig.line, 'invite.long_use');
    });
  });

  group('remarks and suggestions', () {
    test('a suggestion takes the place of an open remark at once', () {
      final rig = _Rig()..openHome();
      expect(rig.state.isRemark, isTrue);

      rig.talk.notifyFinished(MascotTrigger.quizFinished);
      expect(rig.line, 'invite.quiz');
      expect(rig.state.isRemark, isFalse);
      expect(rig.state.moment, isNull);
    });

    test('long use breaks into a remark too', () {
      final rig = _Rig()..openHome();
      rig.use(25);
      expect(rig.line, 'invite.long_use');
      expect(rig.state.speech!.message, contains('25분째'));
    });

    test('a remark never takes the place of a suggestion', () {
      final rig = _Rig()..talk.hostAttached();
      rig.talk.notifyFinished(MascotTrigger.quizFinished);
      rig.openHome();
      rig.talk.setDeadline(MascotDeadline.today);
      rig
        ..pass(minutes: 5)
        ..act();
      expect(rig.line, 'invite.quiz');
    });

    test('a remark does not restart the 25 minutes', () {
      final rig = _Rig()..use(24);
      rig.welcomed();
      expect(rig.line, isNull);
      rig.use(1);
      expect(rig.line, 'invite.long_use');
    });

    test('a remark starts no quiet time', () {
      final rig = _Rig()..welcomed();
      rig.talk.notifyFinished(MascotTrigger.quizFinished);
      expect(rig.line, 'invite.quiz');
    });

    test('in the 10 quiet minutes a finished quiz gets a word instead of a '
        'suggestion', () {
      final rig = _Rig()..talk.hostAttached();
      rig.suggestAndDecline();

      rig.pass(minutes: 2);
      rig.talk.notifyFinished(MascotTrigger.quizFinished);
      expect(rig.line, 'quiz_done.1');
      expect(rig.state.isRemark, isTrue);
      expect(rig.state.reaction, MascotReaction.praise);

      rig
        ..tap()
        ..pass(minutes: 2);
      rig.talk.notifyFinished(MascotTrigger.reviewFinished);
      expect(rig.line, 'review_done.1');

      // The quiet time was not made longer by those words.
      rig
        ..tap()
        ..pass(minutes: 6);
      rig.talk.notifyFinished(MascotTrigger.quizFinished);
      expect(rig.line, 'invite.quiz');
    });

    test('that word waits for the result screen, up to a minute', () {
      final rig = _Rig()..talk.hostAttached();
      rig.suggestAndDecline();
      rig.talk.hostDetached();

      rig.pass(minutes: 2);
      rig.talk.notifyFinished(MascotTrigger.reviewFinished);
      expect(rig.line, isNull);
      rig.talk.hostAttached();
      expect(rig.line, 'review_done.1');

      rig
        ..tap()
        ..talk.hostDetached()
        ..pass(minutes: 2);
      rig.talk.notifyFinished(MascotTrigger.quizFinished);
      rig.pass(minutes: 1);
      rig.talk.hostAttached();
      expect(rig.line, isNull);
    });

    test('a tap closes a remark without a nod; the next tap says hello', () {
      final rig = _Rig()..openHome();
      final count = rig.state.reactionCount;
      rig.tap();
      expect(rig.line, isNull);
      expect(rig.state.reactionCount, count);

      rig.tap();
      expect(rig.line, 'greeting');
      expect(rig.state.isRemark, isFalse);
    });

    test('a remark has no buttons to answer', () {
      final rig = _Rig()..openHome();
      rig.talk.reply(MascotReply.accept);
      expect(rig.line, 'welcome.1');
    });

    test('"그만 보기" closes a remark and stops the rest', () {
      final rig = _Rig()..openHome();
      rig.talk.stopShowing();
      expect(rig.line, isNull);
      expect(rig.state.enabled, isFalse);
      rig
        ..pass(minutes: 5)
        ..act();
      expect(rig.line, isNull);
    });
  });

  group('"햄스터 한마디" off', () {
    test('is remembered and closes an open remark', () {
      final rig = _Rig()..openHome();
      expect(rig.state.chatty, isTrue);

      rig.talk.setChatty(false);
      expect(rig.line, isNull);
      expect(rig.state.chatty, isFalse);
      expect(rig.prefs.chatty, isFalse);
      expect(rig.state.enabled, isTrue);
    });

    test('leaves an open suggestion alone', () {
      final rig = _Rig()..talk.hostAttached();
      rig.talk.notifyFinished(MascotTrigger.quizFinished);
      rig.talk.setChatty(false);
      expect(rig.line, 'invite.quiz');
    });

    test('the mascot still suggests breaks, and says nothing else', () {
      final rig = _Rig(chatty: false)..openHome();
      rig.talk.setDeadline(MascotDeadline.today);
      rig.use(24);
      expect(rig.line, isNull);
      rig.use(1);
      expect(rig.line, 'invite.long_use');

      rig.talk.reply(MascotReply.decline);
      rig.pass(minutes: 2);
      rig.talk.notifyFinished(MascotTrigger.quizFinished);
      expect(rig.line, isNull);
    });

    test('turned on again, remarks come back', () {
      final rig = _Rig(chatty: false)..openHome();
      rig.talk.setChatty(true);
      expect(rig.prefs.chatty, isTrue);
      rig.act();
      expect(rig.line, 'welcome.1');
    });
  });

  group('closing by itself', () {
    testWidgets('a remark is gone after 5 seconds, without a nod', (
      tester,
    ) async {
      final rig = _Rig()..openHome();
      final count = rig.state.reactionCount;

      await tester.pump(
        MascotTalkController.remarkTime - const Duration(milliseconds: 1),
      );
      expect(rig.line, 'welcome.1');
      await tester.pump(const Duration(milliseconds: 1));
      expect(rig.line, isNull);
      expect(rig.state.reactionCount, count);
    });

    testWidgets('the next remark counts from when that one closed', (
      tester,
    ) async {
      final rig = _Rig()..openHome();
      rig.talk.setDeadline(MascotDeadline.today);
      rig.pass(seconds: 5);
      await tester.pump(MascotTalkController.remarkTime);
      expect(rig.line, isNull);

      rig
        ..pass(seconds: 59)
        ..act();
      expect(rig.line, isNull);
      rig
        ..pass(seconds: 1)
        ..act();
      expect(rig.line, 'due_today.1');
      await tester.pump(MascotTalkController.remarkTime);
    });

    testWidgets('a suggestion that took a remark\'s place stays', (
      tester,
    ) async {
      final rig = _Rig()..openHome();
      await tester.pump(const Duration(seconds: 2));
      rig.talk.notifyFinished(MascotTrigger.quizFinished);

      await tester.pump(const Duration(seconds: 30));
      expect(rig.line, 'invite.quiz');
    });

    testWidgets('a remark closed by a tap leaves no timer behind', (
      tester,
    ) async {
      final rig = _Rig()..openHome();
      rig.tap();
      rig.tap();
      expect(rig.line, 'greeting');
      await tester.pump(const Duration(seconds: 30));
      expect(rig.line, 'greeting');
    });
  });
}
