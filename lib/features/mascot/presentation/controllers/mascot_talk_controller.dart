import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_exercise.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_moment.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_speech.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_trigger.dart';
import 'package:tutoring/features/mascot/domain/mascot_lines.dart';
import 'package:tutoring/features/mascot/domain/remark_rules.dart';
import 'package:tutoring/features/mascot/domain/usage_tracker.dart';
import 'package:tutoring/features/mascot/presentation/services/mascot_prefs.dart';

class MascotTalkState {
  const MascotTalkState({
    required this.enabled,
    this.chatty = true,
    this.speech,
    this.moment,
    this.exercise,
    this.reaction,
    this.reactionCount = 0,
  });

  /// False once the user chose "그만 보기": no mascot, no talking.
  final bool enabled;

  /// False once the user turned "햄스터 한마디" off: the mascot only
  /// suggests breaks.
  final bool chatty;

  /// What the speech bubble shows now, or null when it is closed.
  final MascotSpeech? speech;

  /// The moment an open remark is about; null for a suggestion.
  final MascotMoment? moment;

  /// The exercise the mascot shows while its bubble asks to be followed;
  /// null at any other time.
  final MascotExercise? exercise;

  /// The mascot's last reaction. [reactionCount] goes up with every new
  /// one, so the same reaction twice in a row is still seen as new.
  final MascotReaction? reaction;
  final int reactionCount;

  /// Whether the open bubble is a remark: no buttons, closes by itself.
  bool get isRemark => speech?.isRemark ?? false;
}

/// Decides when the mascot talks and what its bubble shows.
///
/// It talks in two ways.
///
/// A **suggestion** (take a break) has buttons and stays until it is
/// answered. It is made only where a mascot stands (a "host", see
/// `MascotCorner`). A finished quiz waits up to [finishedWait] for one; long
/// use is checked again on every input, so it is told as soon as the
/// learner reaches a screen with the mascot. After any suggestion the
/// mascot suggests nothing for [quietTime] and the long-use count starts
/// again.
///
/// A learner who takes the break gets an **exercise** to follow: the mascot
/// shows one picked at random ([MascotTalkState.exercise]) and its bubble
/// stays until the learner says "다 했어", asks for another one or closes it.
/// The same exercise is not shown twice in a row.
///
/// A **remark** is one short line that closes itself after [remarkTime].
/// `RemarkBook` says how often one may be made. On home the mascot remarks
/// by itself (welcome, back again, a deadline, talking to itself); a screen
/// where it does not stand asks for one with [peekAsks], and the mascot
/// comes out for it. Remarks give way to suggestions and change nothing
/// about them: they do not restart the long-use count and start no quiet
/// time.
class MascotTalkController extends StateNotifier<MascotTalkState> {
  MascotTalkController({
    required DateTime Function() clock,
    required MascotPrefs prefs,
    required int Function(int count) roll,
    UsageTracker? usage,
  }) : _clock = clock,
       _prefs = prefs,
       _roll = roll,
       usage = usage ?? UsageTracker(),
       super(MascotTalkState(enabled: !prefs.hidden, chatty: prefs.chatty));

  /// No new suggestion this long after the last one.
  static const quietTime = Duration(minutes: 10);

  /// How long a finished quiz waits for a screen with the mascot.
  static const finishedWait = Duration(minutes: 10);

  /// How long "잘했어!" stays before the bubble closes itself.
  static const praiseTime = Duration(milliseconds: 2500);

  /// How long a remark stays before its bubble closes itself.
  static const remarkTime = Duration(seconds: 5);

  /// The mascot talks to itself once the learner has stayed on home this
  /// long.
  static const idleAfter = Duration(minutes: 2);

  /// How long a remark on a finished quiz waits for the result screen's
  /// mascot.
  static const remarkWait = Duration(minutes: 1);

  /// Hours of the night, when the welcome is a different one: from
  /// [nightFrom] o'clock until just before [nightUntil] o'clock.
  static const nightFrom = 22;
  static const nightUntil = 5;

  /// Inputs closer together than this count as one.
  static const _activityStep = Duration(seconds: 1);

  final DateTime Function() _clock;
  final MascotPrefs _prefs;
  final int Function(int count) _roll;
  final UsageTracker usage;
  final _book = RemarkBook();

  /// Mascots that stand on screen, and how many of them stand on home.
  int _hosts = 0;
  int _homeHosts = 0;

  /// Screens that are open where the mascot only comes out for a remark.
  int _peeks = 0;

  DateTime? _invitedAt;
  DateTime? _activityAt;
  ({MascotTrigger trigger, DateTime at})? _waiting;
  Timer? _closeTimer;

  /// The exercise shown last, so the next one is another.
  MascotExercise? _lastExercise;

  DateTime? _homeSince;
  bool _welcomed = false;
  MascotAudience? _audience;
  MascotDeadline? _deadline;

  /// A remark that waits for its mascot: on a finished quiz for the result
  /// screen's one, of a peek for the standing one to leave.
  ({MascotMoment moment, MascotDue due, DateTime at})? _asked;

  /// The signed-in user touched, typed, scrolled or is watching a video.
  void recordActivity() {
    if (!mounted) return;
    final now = _clock();
    final last = _activityAt;
    if (last != null &&
        !now.isBefore(last) &&
        now.difference(last) < _activityStep) {
      return;
    }
    _activityAt = now;
    usage.recordActivity(now);
    _speakIfDue(now);
    _remarkIfDue(now, active: true);
  }

  /// The tab or app was covered ([visible] false) or shown again.
  void setVisible(bool visible) {
    if (!mounted) return;
    usage.setVisible(visible, _clock());
  }

  /// The user signed out: nothing carries over to the next user.
  void signedOut() {
    if (!mounted) return;
    usage.reset();
    _activityAt = null;
    _invitedAt = null;
    _waiting = null;
    _asked = null;
    _welcomed = false;
    _audience = null;
    _deadline = null;
    _lastExercise = null;
    _close();
    _book.reset();
  }

  /// A quiz or a review retry was just finished. While the mascot may not
  /// suggest a stretch it says a word about it instead.
  void notifyFinished(MascotTrigger trigger) {
    if (!mounted || !state.enabled) return;
    final now = _clock();
    if (_isQuiet(now)) {
      if (!state.chatty) return;
      final moment = switch (trigger) {
        MascotTrigger.quizFinished => MascotMoment.quizFinished,
        MascotTrigger.reviewFinished => MascotMoment.reviewFinished,
        MascotTrigger.longUse => null,
      };
      if (moment == null) return;
      _asked = (moment: moment, due: MascotDue.none, at: now);
      _remarkIfDue(now);
      return;
    }
    _waiting = (trigger: trigger, at: now);
    _speakIfDue(now);
  }

  /// A mascot came on screen to stay; [home] when that screen is home.
  void hostAttached({bool home = false}) {
    if (!mounted) return;
    final now = _clock();
    _hosts += 1;
    var cameBack = false;
    if (home) {
      _homeHosts += 1;
      if (_homeHosts == 1) {
        _homeSince = now;
        cameBack = _welcomed;
      }
    }
    _speakIfDue(now);
    _remarkIfDue(now, cameBack: cameBack);
  }

  /// A standing mascot left the screen. With none left, its bubble closes.
  void hostDetached({bool home = false}) {
    if (!mounted) return;
    if (_hosts > 0) _hosts -= 1;
    if (home && _homeHosts > 0) {
      _homeHosts -= 1;
      if (_homeHosts == 0) _homeSince = null;
    }
    if (_hosts > 0) return;
    if (!_isPeekRemark) _close();
    // A screen that asked for a remark while this mascot was still there.
    _remarkIfDue(_clock());
  }

  /// A screen where the mascot only comes out for a remark was opened.
  void peekAttached() {
    if (!mounted) return;
    _peeks += 1;
  }

  /// Such a screen was closed or covered. With none left, its remark
  /// closes.
  void peekDetached() {
    if (!mounted) return;
    if (_peeks > 0) _peeks -= 1;
    if (_peeks > 0) return;
    if (_asked?.moment.peek ?? false) _asked = null;
    if (_isPeekRemark) _close();
  }

  /// Such a screen asks the mascot to come out and remark on [moment]. It
  /// does when the rules allow it, and waits for a mascot that still
  /// stands on the screen before to leave, so there is never more than one.
  /// [due] is the deadline of the quiz that is started.
  void peekAsks(MascotMoment moment, {MascotDue due = MascotDue.none}) {
    assert(moment.peek, '$moment is remarked on where the mascot stands');
    if (!mounted || !moment.peek || _peeks == 0) return;
    if (!state.enabled || !state.chatty) return;
    final now = _clock();
    _asked = (moment: moment, due: due, at: now);
    _remarkIfDue(now);
  }

  /// Who is using the app, once that is known; null while it is not. The
  /// welcome waits for it.
  void setAudience(MascotAudience? audience) {
    if (!mounted || _audience == audience) return;
    _audience = audience;
    if (audience != null) _remarkIfDue(_clock());
  }

  /// How close the nearest deadline of an unfinished quiz is; null when
  /// none is close.
  void setDeadline(MascotDeadline? deadline) {
    if (!mounted || _deadline == deadline) return;
    _deadline = deadline;
    if (deadline != null) _remarkIfDue(_clock());
  }

  /// The mascot was tapped: a remark closes; with nothing open it says
  /// hello.
  void tapMascot() {
    if (!mounted || !state.enabled) return;
    if (state.isRemark) {
      _close();
    } else if (state.speech == null) {
      _say(MascotLines.greeting, MascotReaction.greet);
    }
  }

  /// A button of the bubble was pressed.
  void reply(MascotReply reply) {
    if (!mounted || state.speech == null || state.isRemark) return;
    switch (reply) {
      case MascotReply.accept:
        final now = _clock();
        _invitedAt = now;
        usage.restart(now);
        _showExercise();
      case MascotReply.decline:
        _close(reaction: MascotReaction.nod);
      case MascotReply.done:
        _say(MascotLines.praise, MascotReaction.praise);
        _closeTimer = Timer(praiseTime, _close);
      case MascotReply.another:
        if (state.exercise != null) _showExercise();
    }
  }

  /// Picks an exercise other than the last one and has the mascot show it.
  void _showExercise() {
    final choices = [
      for (final exercise in MascotExercise.values)
        if (exercise != _lastExercise) exercise,
    ];
    final exercise = choices[_roll(choices.length)];
    _lastExercise = exercise;
    _say(
      MascotLines.exercise(exercise),
      MascotReaction.follow,
      exercise: exercise,
    );
  }

  /// The bubble's close button, or a tap on a remark.
  void close() {
    if (!mounted || state.speech == null) return;
    if (state.isRemark) {
      _close();
    } else {
      _close(reaction: MascotReaction.nod);
    }
  }

  /// "그만 보기": hides the mascot until it is turned on again in 마이.
  void stopShowing() => setEnabled(false);

  void setEnabled(bool enabled) {
    if (!mounted) return;
    _prefs.hidden = !enabled;
    if (!enabled) {
      _waiting = null;
      _asked = null;
    }
    _close();
    state = MascotTalkState(
      enabled: enabled,
      chatty: state.chatty,
      reaction: state.reaction,
      reactionCount: state.reactionCount,
    );
  }

  /// "햄스터 한마디" in 마이: whether the mascot makes remarks.
  void setChatty(bool chatty) {
    if (!mounted) return;
    _prefs.chatty = chatty;
    if (!chatty) {
      _asked = null;
      if (state.isRemark) _close();
    }
    state = MascotTalkState(
      enabled: state.enabled,
      chatty: chatty,
      speech: state.speech,
      moment: state.moment,
      exercise: state.exercise,
      reaction: state.reaction,
      reactionCount: state.reactionCount,
    );
  }

  bool get _isPeekRemark => state.moment?.peek ?? false;

  bool _isQuiet(DateTime now) {
    final invitedAt = _invitedAt;
    return invitedAt != null &&
        !now.isBefore(invitedAt) &&
        now.difference(invitedAt) < quietTime;
  }

  void _speakIfDue(DateTime now) {
    if (!state.enabled || _hosts == 0) return;
    // A suggestion takes the place of a remark, never of another
    // suggestion.
    if (state.speech != null && !state.isRemark) return;
    if (_isQuiet(now)) return;
    final waiting = _waiting;
    if (waiting != null) {
      _waiting = null;
      if (!now.isBefore(waiting.at) &&
          now.difference(waiting.at) < finishedWait) {
        _invite(waiting.trigger, now);
        return;
      }
    }
    if (usage.isDue(now)) _invite(MascotTrigger.longUse, now);
  }

  void _invite(MascotTrigger trigger, DateTime now) {
    final usedMinutes = usage.used.inMinutes;
    _invitedAt = now;
    usage.restart(now);
    _say(
      MascotLines.invitation(trigger, usedMinutes: usedMinutes),
      MascotReaction.greet,
    );
  }

  /// Makes the remark that is due now, if any. First what a screen asked
  /// for, then what the mascot says on home by itself: the welcome, a
  /// deadline, "back again" ([cameBack]: home has just shown again) and
  /// talking to itself ([active]: the learner has just done something).
  void _remarkIfDue(
    DateTime now, {
    bool cameBack = false,
    bool active = false,
  }) {
    if (!state.enabled || !state.chatty) return;
    if (state.speech != null) {
      // What is on screen came first. A remark that loses its turn is
      // dropped, not made up for later; so is the welcome.
      _asked = null;
      if (_homeHosts > 0 && _audience != null) _welcomed = true;
      return;
    }
    if (_remarkAsked(now)) return;
    if (_homeHosts == 0) return;

    if (!_welcomed) {
      final audience = _audience;
      if (audience == null) return;
      _welcomed = true;
      _remark(
        MascotMoment.welcome,
        MascotLines.remarks(
          MascotMoment.welcome,
          audience: audience,
          night: now.hour >= nightFrom || now.hour < nightUntil,
        ),
        now,
      );
      return;
    }
    final deadline = _deadline;
    if (deadline != null && _book.allows(MascotMoment.deadline, now)) {
      _remark(
        MascotMoment.deadline,
        MascotLines.remarks(MascotMoment.deadline, deadline: deadline),
        now,
      );
      return;
    }
    if (cameBack && _book.allows(MascotMoment.homeReturn, now)) {
      _remark(
        MascotMoment.homeReturn,
        MascotLines.remarks(MascotMoment.homeReturn),
        now,
      );
      return;
    }
    final homeSince = _homeSince;
    if (active &&
        homeSince != null &&
        !now.isBefore(homeSince) &&
        now.difference(homeSince) >= idleAfter &&
        _book.allows(MascotMoment.idle, now)) {
      _remark(MascotMoment.idle, MascotLines.remarks(MascotMoment.idle), now);
    }
  }

  /// Makes the remark a screen asked for when its mascot is there. Returns
  /// true when nothing else should be said now.
  bool _remarkAsked(DateTime now) {
    final asked = _asked;
    if (asked == null) return false;
    if (asked.moment.peek) {
      if (_peeks == 0) {
        _asked = null;
        return false;
      }
      // The mascot of the screen before is still there: wait until it
      // has left.
      if (_hosts > 0) return true;
    } else {
      if (now.isBefore(asked.at) || now.difference(asked.at) >= remarkWait) {
        _asked = null;
        return false;
      }
      // The result screen's mascot is not there yet.
      if (_hosts == 0) return true;
    }
    _asked = null;
    if (!_book.allows(asked.moment, now)) return false;
    _remark(
      asked.moment,
      MascotLines.remarks(asked.moment, due: asked.due),
      now,
    );
    return true;
  }

  void _remark(MascotMoment moment, List<MascotSpeech> lines, DateTime now) {
    final line = _book.pick(moment, lines, _roll);
    _book.said(moment, line, now);
    _say(line, moment.reaction, moment: moment);
    _closeTimer = Timer(remarkTime, _close);
  }

  void _say(
    MascotSpeech speech,
    MascotReaction reaction, {
    MascotMoment? moment,
    MascotExercise? exercise,
  }) {
    _closeTimer?.cancel();
    state = MascotTalkState(
      enabled: state.enabled,
      chatty: state.chatty,
      speech: speech,
      moment: moment,
      exercise: exercise,
      reaction: reaction,
      reactionCount: state.reactionCount + 1,
    );
  }

  void _close({MascotReaction? reaction}) {
    _closeTimer?.cancel();
    if (!mounted || (state.speech == null && reaction == null)) return;
    if (state.speech != null) _book.bubbleClosed(_clock());
    state = MascotTalkState(
      enabled: state.enabled,
      chatty: state.chatty,
      reaction: reaction ?? state.reaction,
      reactionCount: state.reactionCount + (reaction == null ? 0 : 1),
    );
  }

  @override
  void dispose() {
    _closeTimer?.cancel();
    super.dispose();
  }
}
