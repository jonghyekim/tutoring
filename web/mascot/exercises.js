// 햄스터가 보여 주는 따라 하기 운동.
//
// 운동 하나는 같은 동작을 reps 번 되풀이한다. 한 번에 seconds 초가 걸린다.
// mascot.js 가 프레임마다 apply(p, rep, body) 를 부른다.
//   p    : 이번 한 번이 얼마나 진행됐는지 (0~1)
//   rep  : 몇 번째인지 (0 부터). 왼쪽, 오른쪽을 번갈아 할 때 쓴다.
//   body : 몸과 얼굴을 움직이는 손잡이 (mascot.js 의 ExerciseBody)
//
// p 가 0 일 때의 자세가 운동의 "준비 자세"다. mascot.js 가 서 있는 자세에서
// 준비 자세로, 끝나면 다시 서 있는 자세로 부드럽게 이어 준다.
//
// 이름(key)과 reps 는 Flutter 쪽 MascotExercise 와 같아야 한다
// (test/mascot_domain_test.dart 가 확인한다).
//
// 햄스터는 머리가 크고 팔이 짧다. 팔을 머리 위로 곧게 올리면 볼에 묻혀서,
// "팔을 든다"는 동작은 옆으로 비스듬히 올리는 데까지만 쓴다. 다리와 무릎이
// 없어서 앉았다 일어서는 동작은 없다.

const TAU = Math.PI * 2;

const clamp01 = (v) => Math.min(1, Math.max(0, v));
/** 0~1 을 천천히 출발해서 천천히 멈추는 곡선으로 바꾼다. */
const smooth = (v) => {
  const t = clamp01(v);
  return t * t * (3 - 2 * t);
};
const mix = (from, to, t) => from + (to - from) * t;

/**
 * 올라갔다가(rise) 버티고 내려오는(fall) 곡선. p 가 start~end 사이일 때만
 * 0 보다 크다. rise, fall 은 p 로 잰 길이.
 */
function plateau(p, start, end, rise, fall) {
  if (p <= start || p >= end) return 0;
  if (p < start + rise) return smooth((p - start) / rise);
  if (p > end - fall) return smooth((end - p) / fall);
  return 1;
}

/**
 * 한쪽으로 갔다가 가운데를 지나 반대쪽으로 갔다가 돌아오는 곡선 (-1~1).
 * 양쪽 끝에서 잠깐 멈춘다.
 */
function sideToSide(p) {
  if (p < 0.14) return smooth(p / 0.14);
  if (p < 0.4) return 1;
  if (p < 0.6) return 1 - 2 * smooth((p - 0.4) / 0.2);
  if (p < 0.86) return -1;
  return -1 + smooth((p - 0.86) / 0.14);
}

// 서 있을 때의 팔 (mascot.js 의 REST_POSE 와 같은 값).
const REST_ARM = { raise: -1.2, swing: 0, pitch: -0.35, bend: 0.9 };

/**
 * 한쪽 팔의 자세를 정한다. side 는 햄스터의 왼팔이 1, 오른팔이 -1.
 *   raise : 옆으로 드는 각도. -1.57 이 아래, 0 이 옆으로 수평, + 가 위.
 *   swing : 든 팔을 앞(+)이나 뒤(-)로 돌리는 각도.
 *   pitch : 내린 팔을 앞(-)으로 내미는 각도.
 *   bend  : 팔꿈치를 굽히는 각도.
 */
function arm(body, side, { raise, swing = 0, pitch = 0, bend = 0 }) {
  const name = side > 0 ? 'left' : 'right';
  body.aim(`${name}UpperArm`, pitch, -side * swing, side * raise);
  body.aim(`${name}LowerArm`, 0, -side * bend, 0);
}

/** 두 자세 사이의 팔. t 가 0 이면 from, 1 이면 to. */
function armBetween(body, side, from, to, t) {
  arm(body, side, {
    raise: mix(from.raise, to.raise, t),
    swing: mix(from.swing ?? 0, to.swing ?? 0, t),
    pitch: mix(from.pitch ?? 0, to.pitch ?? 0, t),
    bend: mix(from.bend ?? 0, to.bend ?? 0, t),
  });
}

function bothArmsBetween(body, from, to, t) {
  armBetween(body, 1, from, to, t);
  armBetween(body, -1, from, to, t);
}

export const EXERCISES = {
  // 팔 벌려 뛰기: 뛰면서 팔과 발을 벌리고, 다시 뛰면서 모은다.
  jumpingJacks: {
    reps: 10,
    seconds: 0.85,
    apply(p, rep, body) {
      const open = 0.5 - 0.5 * Math.cos(p * TAU);
      const hop = Math.abs(Math.sin(p * TAU));
      bothArmsBetween(body, REST_ARM, { raise: 0.5, pitch: 0.15, bend: 0.1 }, open);
      body.shift('leftFoot', 0.085 * open, 0, 0);
      body.shift('rightFoot', -0.085 * open, 0, 0);
      body.lift(0.06 * hop);
      // 땅에 닿을 때 눌리고, 떠 있을 때 조금 길어진다.
      body.squash(0.07 * Math.pow(1 - hop, 5) - 0.035 * hop);
      body.add('head', -0.06 * open, 0, 0);
      body.morph('mouthSmileLeft', 0.7);
      body.morph('mouthSmileRight', 0.7);
      body.morph('jawOpen', 0.25 * open);
    },
  },

  // 기지개: 두 팔을 쭉 올리고 몸을 길게 늘여서 5초 버틴다.
  bigStretch: {
    reps: 2,
    seconds: 7,
    apply(p, rep, body) {
      const k = plateau(p, 0, 1, 0.14, 0.12);
      // 버티는 동안 팔이 파르르 떨린다.
      const shake = Math.sin(p * 7 * TAU * 4.5) * 0.035 * k;
      bothArmsBetween(body, REST_ARM, { raise: 0.62 + shake, pitch: 0.2, bend: 0.05 }, k);
      body.squash(-0.075 * k);
      body.lift(0.012 * k);
      body.add('hips', -0.07 * k, 0, 0);
      body.add('head', -0.2 * k, 0, 0);
      body.morph('eyeBlinkLeft', k);
      body.morph('eyeBlinkRight', k);
      body.morph('jawOpen', 0.75 * k);
      body.morph('mouthFunnel', 0.35 * k);
      body.morph('browInnerUp', 0.6 * k);
    },
  },

  // 목 옆으로 기울이기: 한쪽으로 5초, 반대쪽으로 5초.
  neckTilt: {
    reps: 2,
    seconds: 7,
    apply(p, rep, body) {
      const side = rep % 2 === 0 ? 1 : -1;
      const k = plateau(p, 0, 1, 0.14, 0.12);
      body.add('neck', 0, 0, side * 0.14 * k);
      body.add('head', 0, 0, side * 0.36 * k);
      // 반대쪽 어깨는 내려서 목 옆이 늘어나는 느낌을 준다.
      body.shift(side > 0 ? 'leftShoulder' : 'rightShoulder', 0, -0.02 * k, 0);
      body.morph('eyeBlinkLeft', 0.85 * k);
      body.morph('eyeBlinkRight', 0.85 * k);
      body.morph('mouthSmileLeft', 0.45 * k);
      body.morph('mouthSmileRight', 0.45 * k);
    },
  },

  // 고개 좌우로 돌리기: 한쪽을 보고, 천천히 반대쪽을 본다.
  headTurn: {
    reps: 3,
    seconds: 4.4,
    apply(p, rep, body) {
      const a = sideToSide(p);
      body.add('neck', 0, 0.12 * a, 0);
      body.add('head', 0, 0.4 * a, 0);
      body.look(0.7 * a, 0);
    },
  },

  // 어깨 으쓱: 어깨를 귀까지 올렸다가 툭 떨어뜨린다.
  shrug: {
    reps: 5,
    seconds: 2.4,
    apply(p, rep, body) {
      const up = plateau(p, 0, 0.72, 0.22, 0.1);
      // 떨어뜨린 바로 다음에 한 번 출렁인다.
      const drop = plateau(p, 0.66, 0.9, 0.08, 0.16);
      bothArmsBetween(body, REST_ARM, { raise: -0.95, pitch: -0.2, bend: 1.15 }, up);
      body.shift('leftShoulder', 0.012 * up, 0.075 * up, 0);
      body.shift('rightShoulder', -0.012 * up, 0.075 * up, 0);
      body.shift('neck', 0, -0.03 * up, 0);
      body.add('head', 0.07 * up, 0, 0);
      body.squash(-0.025 * up + 0.04 * drop);
      body.morph('eyeSquintLeft', 0.7 * up);
      body.morph('eyeSquintRight', 0.7 * up);
      body.morph('mouthPucker', 0.5 * up);
      body.morph('browDownLeft', 0.4 * up);
      body.morph('browDownRight', 0.4 * up);
    },
  },

  // 팔 돌리기: 두 팔을 옆으로 뻗고 원을 그린다. 앞으로 5번, 뒤로 5번.
  armCircles: {
    reps: 10,
    seconds: 1.2,
    apply(p, rep, body) {
      const direction = rep < 5 ? 1 : -1;
      const angle = p * TAU * direction;
      const pose = {
        raise: 0.1 + 0.42 * Math.cos(angle),
        swing: 0.42 * Math.sin(angle),
        bend: 0.05,
      };
      arm(body, 1, pose);
      arm(body, -1, pose);
      body.add('chest', 0.03 * Math.sin(angle), 0, 0);
    },
  },

  // 옆구리 늘리기: 한 팔을 들고 몸을 옆으로 기울여 5초, 반대쪽도 5초.
  sideBend: {
    reps: 2,
    seconds: 7,
    apply(p, rep, body) {
      const side = rep % 2 === 0 ? 1 : -1;
      const k = plateau(p, 0, 1, 0.14, 0.12);
      body.add('hips', 0, 0, side * 0.2 * k);
      body.add('spine', 0, 0, side * 0.1 * k);
      body.add('head', 0, 0, side * 0.12 * k);
      // 기울이는 반대쪽 팔을 들고, 다른 팔은 허리에 둔다.
      armBetween(body, side, REST_ARM, { raise: 0.75, pitch: 0.1, bend: 0.2 }, k);
      armBetween(body, -side, REST_ARM, { raise: -0.85, pitch: -0.1, bend: 1.5 }, k);
      body.morph('eyeBlinkLeft', 0.5 * k);
      body.morph('eyeBlinkRight', 0.5 * k);
      body.morph('mouthSmileLeft', 0.4 * k);
      body.morph('mouthSmileRight', 0.4 * k);
    },
  },

  // 몸통 비틀기: 팔을 가슴 앞에 모으고 몸을 좌우로 돌린다.
  twist: {
    reps: 3,
    seconds: 4.4,
    apply(p, rep, body) {
      const a = sideToSide(p);
      const guard = { raise: -0.25, swing: 0.35, bend: 1.7 };
      arm(body, 1, guard);
      arm(body, -1, guard);
      body.add('hips', 0, 0.3 * a, 0);
      body.add('spine', 0, 0.24 * a, 0);
      body.add('chest', 0, 0.24 * a, 0);
      // 머리는 몸보다 덜 돌려서 얼굴이 계속 보이게 한다.
      body.add('head', 0, -0.42 * a, 0);
      body.look(0.3 * a, 0);
    },
  },

  // 눈 꼭 감았다 뜨기: 꼭 감고 버티다가 크게 뜬다.
  eyeSqueeze: {
    reps: 5,
    seconds: 2.6,
    framing: 'face',
    apply(p, rep, body) {
      const shut = plateau(p, 0, 0.56, 0.12, 0.08);
      const wide = plateau(p, 0.56, 0.96, 0.08, 0.12);
      for (const side of ['Left', 'Right']) {
        body.morph(`eyeBlink${side}`, shut);
        body.morph(`eyeSquint${side}`, shut);
        body.morph(`cheekSquint${side}`, shut);
        body.morph(`browDown${side}`, shut);
        body.morph(`noseSneer${side}`, 0.5 * shut);
        body.morph(`eyeWide${side}`, wide);
        body.morph(`browOuterUp${side}`, 0.9 * wide);
      }
      body.morph('browInnerUp', 0.6 * wide);
      body.morph('faceSquash', 0.2 * shut);
      body.add('head', 0.06 * shut - 0.05 * wide, 0, 0);
    },
  },

  // 볼 부풀리기: 볼에 바람을 넣고 버티다가 뺀다.
  cheekPuff: {
    reps: 5,
    seconds: 2.4,
    framing: 'face',
    apply(p, rep, body) {
      const puff = plateau(p, 0, 0.74, 0.16, 0.08);
      body.morph('cheekPuff', puff);
      body.morph('mouthPucker', 0.7 * puff);
      body.morph('eyeWideLeft', 0.35 * puff);
      body.morph('eyeWideRight', 0.35 * puff);
      body.morph('browOuterUpLeft', 0.4 * puff);
      body.morph('browOuterUpRight', 0.4 * puff);
      body.add('head', -0.04 * puff, 0, 0);
    },
  },
};
