import 'package:tutoring/features/mascot/domain/entities/mascot_exercise.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_moment.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_speech.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_trigger.dart';

/// Everything the mascot says, in one place.
///
/// Every line has an id that stays the same when its wording changes
/// ([MascotSpeech.id]); a line's voice file is stored under it. Give a new
/// line a new id and never reuse an old one.
///
/// No message says what something is good for. Only an exercise guide whose
/// claim has a checked source says so, in [MascotSpeech.note] together with
/// that source; see [MascotLines.exerciseNote].
///
/// A remark has to fit the phone's bubble in two lines: about 15 letters a
/// line, spaces included. What to do in an exercise guide has to fit one
/// line of the narrower bubble beside the bigger mascot: at most 11 letters,
/// spaces and marks not counted. `test/mascot_lines_test.dart` checks both.
abstract final class MascotLines {
  static const acceptLabel = '할래';
  static const declineLabel = '괜찮아';
  static const laterLabel = '나중에';
  static const doneLabel = '다 했어';
  static const anotherLabel = '다른 거';
  static const exerciseNowLabel = '같이 운동할래';

  /// The mascot suggests a break because of [trigger]. [usedMinutes] is
  /// how long the learner has been at it, for [MascotTrigger.longUse]; that
  /// line is the only one whose wording changes.
  static MascotSpeech invitation(
    MascotTrigger trigger, {
    required int usedMinutes,
  }) => switch (trigger) {
    MascotTrigger.quizFinished => const MascotSpeech(
      id: 'invite.quiz',
      message: '퀴즈 끝! 수고했어.\n잠깐 스트레칭 할래?',
      actions: [
        MascotSpeechAction(
          reply: MascotReply.accept,
          label: acceptLabel,
          primary: true,
        ),
        MascotSpeechAction(reply: MascotReply.decline, label: declineLabel),
      ],
      offersStop: true,
    ),
    MascotTrigger.reviewFinished => const MascotSpeech(
      id: 'invite.review',
      message: '복습 끝! 수고했어.\n잠깐 스트레칭 할래?',
      actions: [
        MascotSpeechAction(
          reply: MascotReply.accept,
          label: acceptLabel,
          primary: true,
        ),
        MascotSpeechAction(reply: MascotReply.decline, label: declineLabel),
      ],
      offersStop: true,
    ),
    MascotTrigger.longUse => MascotSpeech(
      id: 'invite.long_use',
      message: '벌써 $usedMinutes분째 공부 중이야.\n잠깐 쉬었다 할래?',
      actions: const [
        MascotSpeechAction(
          reply: MascotReply.accept,
          label: acceptLabel,
          primary: true,
        ),
        MascotSpeechAction(reply: MascotReply.decline, label: laterLabel),
      ],
      offersStop: true,
    ),
  };

  /// The learner tapped the mascot.
  static const greeting = MascotSpeech(
    id: 'greeting',
    message: '안녕! 쉴 때 되면 내가 말 걸게.',
    actions: [
      MascotSpeechAction(
        reply: MascotReply.accept,
        label: exerciseNowLabel,
        primary: true,
      ),
    ],
  );

  /// The learner takes the break: the mascot shows [exercise] and asks to
  /// be followed. The first line is the same for every exercise, the second
  /// says what to do. The bubble adds how far the mascot has got.
  static MascotSpeech exercise(MascotExercise exercise) {
    final (id, how) = switch (exercise) {
      MascotExercise.jumpingJacks => ('jumping_jacks', '폴짝폴짝, 잠 깨자!'),
      MascotExercise.bigStretch => ('big_stretch', '두 팔을 쭉 뻗고 버텨!'),
      MascotExercise.neckTilt => ('neck_tilt', '고개를 어깨 쪽으로 천천히.'),
      MascotExercise.headTurn => ('head_turn', '고개를 옆으로 천천히 돌려.'),
      MascotExercise.shrug => ('shrug', '어깨를 귀까지 올렸다가 툭!'),
      MascotExercise.armCircles => ('arm_circles', '두 팔로 동그라미를 그려.'),
      MascotExercise.sideBend => ('side_bend', '한 팔을 들고 옆으로 기울여.'),
      MascotExercise.twist => ('twist', '몸통을 좌우로 천천히 돌려.'),
      MascotExercise.eyeSqueeze => ('eye_squeeze', '눈을 꼭 감았다가 크게 떠.'),
      MascotExercise.cheekPuff => ('cheek_puff', '볼에 바람을 빵빵하게 넣어.'),
    };
    return MascotSpeech(
      id: 'exercise.$id',
      title: exercise.label,
      message: '$followMe\n$how',
      note: exerciseNote(exercise),
      actions: const [
        MascotSpeechAction(
          reply: MascotReply.done,
          label: doneLabel,
          primary: true,
        ),
        MascotSpeechAction(reply: MascotReply.another, label: anotherLabel),
      ],
    );
  }

  /// How every exercise guide begins.
  static const followMe = '날 따라 해 봐!';

  /// The small print of an exercise guide: what a study or a clinic says,
  /// with its source. Null for a move without a source that was read.
  ///
  /// Each note says what the source found and for whom, not that this one
  /// move does the same. Sources, read on 2026-12-10:
  ///
  /// - [MascotExercise.jumpingJacks]: McMaster University news, 2018-04-17,
  ///   "Sweat so you don't forget" (study by Fenesi and Heisz, Journal of
  ///   Applied Research in Memory and Cognition). First-year students who
  ///   did brief calisthenic exercises in the breaks of a 50-minute online
  ///   lecture paid more attention and understood more than those who
  ///   played a video game or took no break. The page names no exercise.
  ///   https://news.mcmaster.ca/sweat-so-you-dont-forget/
  /// - [MascotExercise.neckTilt]: Tunwattanapong, Kongkasuwan and
  ///   Kuptniratsaikul, Clinical Rehabilitation 2016;30(1):64-72,
  ///   doi:10.1177/0269215515575747. 96 office workers who had neck pain
  ///   for three months or longer; those who stretched neck and shoulders
  ///   twice a day, five days a week for four weeks had less pain than those
  ///   who only got a leaflet. The abstract names no single stretch.
  /// - [MascotExercise.eyeSqueeze]: Cleveland Clinic, "Computer Vision
  ///   Syndrome", last updated 2025-12-19. People blink about a third less
  ///   at a screen, which dries the eyes; blinking moistens them.
  ///   https://my.clevelandclinic.org/health/diseases/24802-computer-vision-syndrome
  static String? exerciseNote(MascotExercise exercise) => switch (exercise) {
    MascotExercise.jumpingJacks => '강의 중 잠깐 운동한 대학생이 더 잘 집중했대. (맥마스터대, 2018)',
    MascotExercise.neckTilt =>
      '목 아픈 사무직이 4주간 목·어깨를 늘리니 덜 아팠대. (Clin Rehabil, 2016)',
    MascotExercise.eyeSqueeze => '화면을 보면 눈을 덜 깜빡여서 눈이 마른대. (클리블랜드 클리닉)',
    _ => null,
  };

  /// The exercise is done.
  static const praise = MascotSpeech(id: 'praise', message: '잘했어!');

  // Remarks: short lines in passing. The mascot picks one of a list and
  // does not say the same one twice in a row.

  static const welcome = [
    MascotSpeech.remark('welcome.1', '어서 와! 기다리고 있었어.'),
    MascotSpeech.remark('welcome.2', '왔구나! 오늘도 같이 하자.'),
    MascotSpeech.remark('welcome.3', '안녕! 오늘은 뭐부터 할까?'),
  ];

  static const welcomeTutor = [
    MascotSpeech.remark('welcome_tutor.1', '어서 와! 오늘 수업 준비도 파이팅!'),
    MascotSpeech.remark('welcome_tutor.2', '왔구나! 오늘은 뭘 가르칠 거야?'),
  ];

  /// Said instead of the two above from 22:00 to 04:59.
  static const welcomeNight = [
    MascotSpeech.remark('welcome_night.1', '늦은 시간이네. 무리하지 마!'),
    MascotSpeech.remark('welcome_night.2', '밤에도 왔구나. 조금만 하고 자자.'),
  ];

  static const homeReturn = [
    MascotSpeech.remark('home_return.1', '다녀왔어? 수고했어!'),
    MascotSpeech.remark('home_return.2', '돌아왔네! 다음은 뭐 할래?'),
    MascotSpeech.remark('home_return.3', '어, 왔어? 잘하고 있어!'),
  ];

  static const dueToday = [
    MascotSpeech.remark('due_today.1', '오늘 마감인 퀴즈가 있어!'),
    MascotSpeech.remark('due_today.2', '오늘까지인 퀴즈, 잊지 않았지?'),
  ];

  static const dueTomorrow = [
    MascotSpeech.remark('due_tomorrow.1', '내일 마감인 퀴즈가 있어.'),
    MascotSpeech.remark('due_tomorrow.2', '내일까지인 퀴즈가 있어. 미리 풀까?'),
  ];

  static const idle = [
    MascotSpeech.remark('idle.1', '해바라기씨 먹고 싶다…'),
    MascotSpeech.remark('idle.2', '오늘 볼이 좀 빵빵한가?'),
    MascotSpeech.remark('idle.3', '쳇바퀴 한 바퀴 돌고 올까…'),
    MascotSpeech.remark('idle.4', '꾸벅… 앗, 안 졸았어!'),
    MascotSpeech.remark('idle.5', '심심하면 나 한번 눌러 봐.'),
  ];

  static const quizStart = [
    MascotSpeech.remark('quiz_start.1', '퀴즈 파이팅!'),
    MascotSpeech.remark('quiz_start.2', '천천히 읽고 풀어 봐. 할 수 있어!'),
    MascotSpeech.remark('quiz_start.3', '틀려도 괜찮아. 복습하면 되지!'),
  ];

  /// Starting a quiz that has a deadline on a later day.
  static const dueQuizLater = [
    MascotSpeech.remark('due_quiz_later.1', '마감 전에 시작했네. 멋져!'),
    MascotSpeech.remark('due_quiz_later.2', '미리미리 하는구나. 파이팅!'),
  ];

  static const dueQuizToday = [
    MascotSpeech.remark('due_quiz_today.1', '오늘 마감이야. 차분하게 풀자!'),
    MascotSpeech.remark('due_quiz_today.2', '오늘까지인 퀴즈네. 파이팅!'),
  ];

  static const dueQuizOverdue = [
    MascotSpeech.remark('due_quiz_overdue.1', '늦어도 괜찮아. 끝까지 해 보자!'),
    MascotSpeech.remark('due_quiz_overdue.2', '지금이라도 하는 게 멋져!'),
  ];

  static const reviewStart = [
    MascotSpeech.remark('review_start.1', '복습 시작! 이번엔 맞힐 수 있어.'),
    MascotSpeech.remark('review_start.2', '틀린 문제 다시 보는 거, 멋져!'),
    MascotSpeech.remark('review_start.3', '천천히 다시 풀어 보자.'),
  ];

  static const quizDone = [
    MascotSpeech.remark('quiz_done.1', '퀴즈 끝! 수고했어.'),
    MascotSpeech.remark('quiz_done.2', '하나 더 끝냈네. 대단해!'),
  ];

  static const reviewDone = [
    MascotSpeech.remark('review_done.1', '복습 끝! 수고했어.'),
    MascotSpeech.remark('review_done.2', '복습까지 했네. 대단해!'),
  ];

  static const noteOpened = [
    MascotSpeech.remark('note_open.1', '노트 읽는구나. 천천히 읽어 봐.'),
    MascotSpeech.remark('note_open.2', '모르는 건 AI한테 물어봐도 돼.'),
    MascotSpeech.remark('note_open.3', '중요한 데는 강조해 둬!'),
  ];

  static const videoOpened = [
    MascotSpeech.remark('video_open.1', '영상 보는구나. 편하게 봐!'),
    MascotSpeech.remark('video_open.2', '놓친 데는 돌려 봐도 돼.'),
  ];

  /// The lines to choose from at [moment].
  ///
  /// [audience] and [night] matter for [MascotMoment.welcome], [deadline]
  /// for [MascotMoment.deadline] and [due] for [MascotMoment.quizStart].
  static List<MascotSpeech> remarks(
    MascotMoment moment, {
    MascotAudience audience = MascotAudience.student,
    bool night = false,
    MascotDeadline deadline = MascotDeadline.today,
    MascotDue due = MascotDue.none,
  }) => switch (moment) {
    MascotMoment.welcome =>
      night
          ? welcomeNight
          : audience == MascotAudience.tutor
          ? welcomeTutor
          : welcome,
    MascotMoment.homeReturn => homeReturn,
    MascotMoment.deadline =>
      deadline == MascotDeadline.today ? dueToday : dueTomorrow,
    MascotMoment.idle => idle,
    MascotMoment.quizStart => switch (due) {
      MascotDue.none => quizStart,
      MascotDue.later => dueQuizLater,
      MascotDue.today => dueQuizToday,
      MascotDue.overdue => dueQuizOverdue,
    },
    MascotMoment.reviewStart => reviewStart,
    MascotMoment.quizFinished => quizDone,
    MascotMoment.reviewFinished => reviewDone,
    MascotMoment.noteOpened => noteOpened,
    MascotMoment.videoOpened => videoOpened,
  };

  /// Every list of remarks.
  static const remarkLists = [
    welcome,
    welcomeTutor,
    welcomeNight,
    homeReturn,
    dueToday,
    dueTomorrow,
    idle,
    quizStart,
    dueQuizLater,
    dueQuizToday,
    dueQuizOverdue,
    reviewStart,
    quizDone,
    reviewDone,
    noteOpened,
    videoOpened,
  ];

  /// Every line the mascot can say, the list a voice is made from. The
  /// long-use line stands here with 25 minutes.
  static List<MascotSpeech> get all => [
    for (final trigger in MascotTrigger.values)
      invitation(trigger, usedMinutes: 25),
    greeting,
    for (final exercise in MascotExercise.values)
      MascotLines.exercise(exercise),
    praise,
    for (final list in remarkLists) ...list,
  ];
}
