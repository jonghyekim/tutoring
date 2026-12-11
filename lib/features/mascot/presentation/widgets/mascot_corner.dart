import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tutoring/core/theme/app_tokens.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_exercise.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_framing.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_gesture.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_moment.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_mood.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_speech.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_trigger.dart';
import 'package:tutoring/features/mascot/presentation/controllers/mascot_controller.dart';
import 'package:tutoring/features/mascot/presentation/controllers/mascot_providers.dart';
import 'package:tutoring/features/mascot/presentation/controllers/mascot_talk_controller.dart';
import 'package:tutoring/features/mascot/presentation/widgets/mascot_bubble.dart';
import 'package:tutoring/features/mascot/presentation/widgets/mascot_view.dart';

/// The mascot in the bottom left corner of a screen, with its speech bubble
/// to its right.
///
/// **Standing** (the default constructor): it is there as long as the
/// screen shows. Put it in the screen's floating button slot:
///
/// ```dart
/// AppResponsiveScaffold(
///   floatingActionButton: const MascotCorner(),
///   floatingActionButtonLocation: FloatingActionButtonLocation.startFloat,
/// )
/// ```
///
/// The slot keeps it above the bottom tabs and leaves the page layout alone.
/// A screen whose content reaches the bottom should keep [reservedHeight]
/// free there, or [talkingHeight] when the mascot talks as soon as the
/// screen shows (see `MascotSafeBody`).
///
/// While it shows an exercise for the learner to follow it is bigger
/// ([exerciseSizeFor]) and its bubble counts the repetitions. It then
/// covers some of the page for a while; no room is kept for that.
///
/// **Peeking** ([MascotCorner.peek]): on a screen for working (a quiz, a
/// note, a video) it is not there. When the screen opens it asks the mascot
/// to remark on [moment]; if the mascot does, it comes out, says its line
/// and leaves again a moment after the bubble closed. Put it in the
/// screen's corner slot, which keeps it above a pinned bottom bar:
///
/// ```dart
/// AppResponsiveScaffold(
///   corner: const MascotCorner.peek(moment: MascotMoment.quizStart),
/// )
/// ```
///
/// It draws nothing where the character cannot be drawn (anything but web)
/// and after the user chose "그만 보기". When another page covers its screen
/// it lets the character go, so only one is alive at a time, and brings it
/// back when the screen shows again.
class MascotCorner extends ConsumerStatefulWidget {
  /// The mascot stands here. On [home] it also remarks by itself; for that
  /// it wants to know the [audience] (null while the profile loads) and how
  /// close the nearest [deadline] of an unfinished quiz is.
  const MascotCorner({
    super.key,
    this.home = false,
    this.audience,
    this.deadline,
  }) : moment = null,
       due = MascotDue.none,
       lift = 0;

  /// The mascot comes out here once, to remark on [moment]. [due] is the
  /// deadline of the quiz that is started. [lift] raises it above something
  /// else in the corner, such as a floating button.
  const MascotCorner.peek({
    super.key,
    required MascotMoment this.moment,
    this.due = MascotDue.none,
    this.lift = 0,
  }) : home = false,
       audience = null,
       deadline = null;

  final bool home;
  final MascotAudience? audience;
  final MascotDeadline? deadline;
  final MascotMoment? moment;
  final MascotDue due;
  final double lift;

  static const hamsterKey = Key('mascot-corner-hamster');

  /// Gap the floating button slot keeps from the screen's edges.
  static const margin = 16.0;

  /// Pictures per second while the mascot just stands there, and while it
  /// talks or moves. Drawing is what costs, so it idles slowly.
  static const idleFps = 15;
  static const livelyFps = 30;

  /// How long it keeps drawing fast after the bubble closed, so the last
  /// gesture ends smoothly.
  static const calmDelay = Duration(seconds: 3);

  /// How long a peeking mascot stays after its bubble closed, and how long
  /// it takes to come out and to slip away.
  static const leaveDelay = Duration(milliseconds: 800);
  static const slideTime = Duration(milliseconds: 220);

  /// How far above the mascot's feet a remark's bubble floats, as a part of
  /// the mascot's height.
  static const remarkRise = 0.28;

  static Size sizeFor(ScreenType type) =>
      type == ScreenType.mobile ? const Size(96, 112) : const Size(120, 140);

  /// Its size while it shows an exercise, big enough to follow.
  static Size exerciseSizeFor(ScreenType type) =>
      type == ScreenType.mobile ? const Size(144, 168) : const Size(240, 280);

  /// How long it takes to grow for an exercise and to shrink back.
  static const growTime = Duration(milliseconds: 240);

  /// What the bubble shows before the first repetition, and after the last
  /// one behind the count.
  static const readyLabel = '준비!';
  static const finishedLabel = '끝!';

  /// Height the mascot takes at the bottom of a screen, margins included.
  static double reservedHeight(ScreenType type) =>
      sizeFor(type).height + margin * 2;

  /// The same with its speech bubble open. On a phone the bubble is narrow,
  /// its buttons take two rows and it stands taller than the mascot.
  static double talkingHeight(ScreenType type) =>
      math.max(sizeFor(type).height, type == ScreenType.mobile ? 160.0 : 0.0) +
      margin * 2;

  @override
  ConsumerState<MascotCorner> createState() => _MascotCornerState();
}

class _MascotCornerState extends ConsumerState<MascotCorner> {
  late final MascotTalkController _talk;
  late final bool _supported;
  late bool _enabled;
  bool _onStage = false;
  bool _failed = false;
  bool _attached = false;
  MascotController? _controller;
  bool _readySeen = false;
  MascotReaction? _pendingReaction;

  /// The exercise the character was last told to show.
  MascotExercise? _shownExercise;
  Timer? _calmTimer;

  /// Peeking only: the mascot is out for its remark; it is slipping away;
  /// this screen has asked for its remark.
  bool _out = false;
  bool _leaving = false;
  bool _asked = false;
  Timer? _leaveTimer;

  bool get _isPeek => widget.moment != null;

  @override
  void initState() {
    super.initState();
    _talk = ref.read(mascotTalkProvider.notifier);
    _supported = ref.read(mascotSupportedProvider);
    _enabled = ref.read(mascotTalkProvider).enabled;
    ref.listenManual(mascotTalkProvider, _onTalkChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // False while another page covers this screen.
    _onStage = TickerMode.of(context);
    _sync();
  }

  @override
  void didUpdateWidget(MascotCorner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.audience != oldWidget.audience ||
        widget.deadline != oldWidget.deadline) {
      _tellAboutHome();
    }
  }

  @override
  void dispose() {
    _calmTimer?.cancel();
    _leaveTimer?.cancel();
    _releaseCharacter();
    _setAttached(false);
    super.dispose();
  }

  /// Creates the character when it should be on screen and lets it go when
  /// it should not, and tells the talk controller whether this corner is
  /// there to talk from.
  void _sync() {
    final present = _supported && _enabled && _onStage && !_failed;
    if (!present) {
      _leaveTimer?.cancel();
      _out = false;
      _leaving = false;
    }
    final draw = present && (!_isPeek || _out);
    if (draw && _controller == null) {
      final engine = ref.read(mascotEngineFactoryProvider)(
        framing: MascotFraming.full,
      );
      // A peeking mascot is there only to talk, so it never idles.
      final controller =
          MascotController(engine, framing: MascotFraming.full)
            ..setMaxFps(_isPeek ? MascotCorner.livelyFps : MascotCorner.idleFps)
            ..addListener(_onCharacterChanged);
      _controller = controller;
      unawaited(controller.start());
    } else if (!draw && _controller != null) {
      _calmTimer?.cancel();
      _releaseCharacter();
    }
    _setAttached(present);
  }

  void _releaseCharacter() {
    final controller = _controller;
    if (controller == null) return;
    controller.removeListener(_onCharacterChanged);
    controller.dispose();
    _controller = null;
    _readySeen = false;
    _pendingReaction = null;
    _shownExercise = null;
  }

  /// Tells the talk controller that this corner is (not) on screen.
  /// Deferred, because that can open or close the bubble, which must not
  /// happen while widgets are being built.
  void _setAttached(bool attached) {
    if (_attached == attached) return;
    _attached = attached;
    final talk = _talk;
    final moment = widget.moment;
    if (moment == null) {
      final home = widget.home;
      final audience = widget.audience;
      final deadline = widget.deadline;
      Future.microtask(() {
        if (!attached) {
          talk.hostDetached(home: home);
          return;
        }
        if (home) {
          talk
            ..setAudience(audience)
            ..setDeadline(deadline);
        }
        talk.hostAttached(home: home);
      });
      return;
    }
    // Only the first time: coming back to the screen is not a new start.
    final ask = attached && !_asked;
    if (ask) _asked = true;
    final due = widget.due;
    Future.microtask(() {
      if (!attached) {
        talk.peekDetached();
        return;
      }
      talk.peekAttached();
      if (ask) talk.peekAsks(moment, due: due);
    });
  }

  /// Passes on what the home screen has learned since the mascot came.
  void _tellAboutHome() {
    if (!widget.home || !_attached) return;
    final talk = _talk;
    final audience = widget.audience;
    final deadline = widget.deadline;
    Future.microtask(() {
      talk
        ..setAudience(audience)
        ..setDeadline(deadline);
    });
  }

  /// What this corner shows of what the mascot says: a standing mascot
  /// everything but the remarks of peeking ones, a peeking one only its
  /// own remark.
  MascotSpeech? _speechOf(MascotTalkState talk) {
    final moment = widget.moment;
    if (moment != null) return talk.moment == moment ? talk.speech : null;
    return (talk.moment?.peek ?? false) ? null : talk.speech;
  }

  void _onCharacterChanged() {
    final controller = _controller;
    if (controller == null) return;
    if (controller.status == MascotStatus.failed) {
      // Not right now: the character is in the middle of telling its
      // listeners, and letting it go disposes it.
      Future.microtask(() {
        if (!mounted) return;
        setState(() {
          _failed = true;
          _sync();
        });
      });
      return;
    }
    if (!controller.isReady || _readySeen) return;
    _readySeen = true;
    // Catch up with what happened while the character was still loading.
    final talk = ref.read(mascotTalkProvider);
    _followExercise(talk);
    _showMood(talk);
    final pending = _pendingReaction;
    if (pending != null) {
      _pendingReaction = null;
      _play(pending);
    }
  }

  void _onTalkChanged(MascotTalkState? previous, MascotTalkState next) {
    if (next.enabled != _enabled) {
      setState(() {
        _enabled = next.enabled;
        _sync();
      });
    }
    final talking = _speechOf(next) != null;
    if (_isPeek) _comeOrGo(talking: talking);
    final controller = _controller;
    if (controller == null) return;
    // First, so that a gesture is not asked for while the character still
    // shows the exercise that has just ended.
    _followExercise(next);
    final reaction = next.reaction;
    // A peeking mascot moves only for its own remark, a standing one not
    // for the remarks of others.
    final mine = _isPeek ? talking : !(next.moment?.peek ?? false);
    if (mine &&
        reaction != null &&
        previous?.reactionCount != next.reactionCount) {
      if (controller.isReady) {
        if (controller.maxFps != MascotCorner.livelyFps) {
          controller.setMaxFps(MascotCorner.livelyFps);
        }
        _showMood(next);
        _play(reaction);
      } else {
        _pendingReaction = reaction;
      }
    } else if (controller.isReady) {
      _showMood(next);
    }
    if (!_isPeek) _setPace(talking: talking);
  }

  /// The exercise this corner's mascot is to show: a peeking one shows
  /// none.
  MascotExercise? _exerciseOf(MascotTalkState talk) =>
      _isPeek ? null : talk.exercise;

  /// Has the character show the exercise the bubble is about, or stand
  /// again once the bubble is about something else. Waits for a character
  /// that is still loading.
  void _followExercise(MascotTalkState talk) {
    final controller = _controller;
    if (controller == null || !controller.isReady) return;
    final wanted = _exerciseOf(talk);
    if (wanted == _shownExercise) return;
    _shownExercise = wanted;
    if (wanted == null) {
      controller.stopExercise();
    } else {
      controller.startExercise(wanted);
    }
  }

  void _play(MascotReaction reaction) {
    final gesture = _gestureOf(reaction);
    if (gesture != null) _controller?.play(gesture);
  }

  /// Peeking: comes out when its remark opens, and leaves a moment after
  /// the remark closed.
  void _comeOrGo({required bool talking}) {
    if (talking) {
      _leaveTimer?.cancel();
      _leaveTimer = null;
      if (!_out || _leaving) {
        setState(() {
          _out = true;
          _leaving = false;
          _sync();
        });
      }
    } else if (_out && _leaveTimer == null) {
      _leaveTimer = Timer(MascotCorner.leaveDelay, () {
        if (!mounted) return;
        setState(() => _leaving = true);
        _leaveTimer = Timer(MascotCorner.slideTime, () {
          _leaveTimer = null;
          if (!mounted) return;
          setState(() {
            _out = false;
            _leaving = false;
            _sync();
          });
        });
      });
    }
  }

  /// Happy while it talks. An exercise brings its own face, so the mood
  /// stays out of its way.
  void _showMood(MascotTalkState talk) {
    final controller = _controller;
    if (controller == null) return;
    final happy = _speechOf(talk) != null && _exerciseOf(talk) == null;
    final mood = happy ? MascotMood.happy : MascotMood.neutral;
    if (controller.mood != mood) controller.applyMood(mood);
  }

  /// Fast while talking; slow again a moment after the bubble closed.
  void _setPace({required bool talking}) {
    _calmTimer?.cancel();
    final controller = _controller;
    if (controller == null) return;
    if (talking) {
      if (controller.maxFps != MascotCorner.livelyFps) {
        controller.setMaxFps(MascotCorner.livelyFps);
      }
      return;
    }
    if (controller.maxFps == MascotCorner.idleFps) return;
    _calmTimer = Timer(MascotCorner.calmDelay, () {
      _controller?.setMaxFps(MascotCorner.idleFps);
    });
  }

  static MascotGesture? _gestureOf(MascotReaction reaction) =>
      switch (reaction) {
        MascotReaction.greet => MascotGesture.wave,
        MascotReaction.cheer => MascotGesture.cheer,
        MascotReaction.nod => MascotGesture.nod,
        MascotReaction.praise => MascotGesture.wave,
        MascotReaction.follow => null,
      };

  /// How far the character has got with [exercise], for the bubble.
  static String _progressOf(
    MascotController controller,
    MascotExercise exercise,
  ) {
    if (controller.finishedExercise == exercise) {
      return '${exercise.reps} / ${exercise.reps} ${MascotCorner.finishedLabel}';
    }
    final count =
        controller.exercise == exercise ? controller.exerciseCount : 0;
    return count == 0 ? MascotCorner.readyLabel : '$count / ${exercise.reps}';
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) return const SizedBox.shrink();
    final talk = ref.watch(mascotTalkProvider);
    final speech = _speechOf(talk);
    final exercise = _exerciseOf(talk);
    final size =
        exercise == null
            ? MascotCorner.sizeFor(context.screenType)
            : MascotCorner.exerciseSizeFor(context.screenType);
    final roomWidth =
        MediaQuery.sizeOf(context).width - MascotCorner.margin * 2;
    // A tap says hello or closes a remark; while a suggestion is open its
    // buttons answer. A peeking mascot has nothing to say hello with.
    final onTap =
        speech == null
            ? (_isPeek ? null : _talk.tapMascot)
            : (speech.isRemark ? _talk.close : null);

    Widget corner = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: math.max(size.width, roomWidth)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          AnimatedContainer(
            key: MascotCorner.hamsterKey,
            duration: MascotCorner.growTime,
            curve: Curves.easeOutCubic,
            width: size.width,
            height: size.height,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // The character lets touches through; this catches them.
                Semantics(
                  button: true,
                  label: '마스코트 햄스터',
                  child: MouseRegion(
                    cursor:
                        onTap == null
                            ? SystemMouseCursors.basic
                            : SystemMouseCursors.click,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onTap,
                    ),
                  ),
                ),
                IgnorePointer(
                  child: MascotView(controller: controller, compact: true),
                ),
              ],
            ),
          ),
          if (speech != null)
            Flexible(
              child: Container(
                constraints: const BoxConstraints(
                  maxWidth: MascotBubble.maxWidth,
                ),
                // A remark is a low card: raised, it floats beside the
                // mascot's face instead of its feet.
                padding: EdgeInsets.only(
                  bottom:
                      speech.isRemark
                          ? size.height * MascotCorner.remarkRise
                          : 0,
                ),
                child: _PopIn(
                  key: ValueKey(talk.reactionCount),
                  // The count changes with every repetition; only the
                  // bubble has to follow it.
                  child: ListenableBuilder(
                    listenable: controller,
                    builder:
                        (context, _) => MascotBubble(
                          speech: speech,
                          progress:
                              exercise == null
                                  ? null
                                  : _progressOf(controller, exercise),
                          progressHint: exercise?.amount,
                          tailFromBottom: size.height * 0.5,
                          onReply: _talk.reply,
                          onClose: _talk.close,
                          onStop: _talk.stopShowing,
                        ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    if (_isPeek) {
      corner = Padding(
        padding: EdgeInsets.only(bottom: widget.lift),
        child: _SlideIn(shown: !_leaving, child: corner),
      );
    }
    return corner;
  }
}

/// Fades and grows its child in from the bottom left, where the mascot is.
class _PopIn extends StatelessWidget {
  const _PopIn({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 180),
    curve: Curves.easeOutCubic,
    builder:
        (context, value, child) => Opacity(
          opacity: value,
          child: Transform.scale(
            scale: 0.92 + 0.08 * value,
            alignment: Alignment.bottomLeft,
            child: child,
          ),
        ),
    child: child,
  );
}

/// Lets a peeking mascot come up from below when it is first built, and
/// slip back down when [shown] turns false.
class _SlideIn extends StatelessWidget {
  const _SlideIn({required this.shown, required this.child});

  final bool shown;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: shown ? 1 : 0),
    duration: MascotCorner.slideTime,
    curve: Curves.easeOutCubic,
    builder:
        (context, value, child) => Opacity(
          opacity: value,
          child: FractionalTranslation(
            translation: Offset(0, 0.25 * (1 - value)),
            child: child,
          ),
        ),
    child: child,
  );
}
