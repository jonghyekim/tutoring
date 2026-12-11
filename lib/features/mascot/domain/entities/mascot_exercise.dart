/// A move the character shows several times, for the learner to follow.
///
/// [key] is the exercise's name in `web/mascot/exercises.js`, and [reps] is
/// how many times the character does it there. [amount] says the same to
/// the learner: a move that is held counts once per hold.
enum MascotExercise {
  jumpingJacks('jumpingJacks', '팔 벌려 뛰기', 10, '10번'),
  bigStretch('bigStretch', '기지개', 2, '5초씩 2번'),
  neckTilt('neckTilt', '목 옆으로 기울이기', 2, '양쪽 5초씩'),
  headTurn('headTurn', '고개 좌우로 돌리기', 3, '양쪽 3번씩'),
  shrug('shrug', '어깨 으쓱', 5, '5번'),
  armCircles('armCircles', '팔 돌리기', 10, '앞으로 5번, 뒤로 5번'),
  sideBend('sideBend', '옆구리 늘리기', 2, '양쪽 5초씩'),
  twist('twist', '몸통 비틀기', 3, '양쪽 3번씩'),
  eyeSqueeze('eyeSqueeze', '눈 꼭 감았다 뜨기', 5, '5번'),
  cheekPuff('cheekPuff', '볼 부풀리기', 5, '5번');

  const MascotExercise(this.key, this.label, this.reps, this.amount);

  final String key;
  final String label;
  final int reps;
  final String amount;
}
