// Tugether 마스코트 햄스터. 모델 파일 없이 Three.js 코드로 몸과 얼굴을 만든다.
//
// 이 파일은 "어떻게 생겼나"만 맡는다. 언제 무엇을 움직일지(몸짓, 시선,
// 깜빡임, 그리는 횟수)는 mascot.js 가 정한다.
//
// 얼굴은 세 겹으로 되어 있다.
//   1. 피부: 머리 모양의 메시. 볼을 부풀리거나 턱을 내리면 꼭짓점이 움직인다.
//   2. 이목구비: 눈, 눈썹, 코, 입. 피부 위에 얇게 얹은 작은 메시이고,
//      조절값이 바뀔 때마다 모양을 다시 계산한다.
//   3. 변형: 피부와 이목구비에 똑같이 적용하는 "밀고 당기기" 계산.
//      같은 계산을 쓰기 때문에 얼굴이 찌그러져도 이목구비가 피부에 붙어 있다.

import * as THREE from 'three';

/**
 * 세부 얼굴 조절값의 이름. 값은 0~1.
 *
 * 대부분 ARKit / MediaPipe 얼굴 인식이 쓰는 이름과 같아서, 나중에 카메라로
 * 읽은 표정을 그대로 넣을 수 있다. Left / Right 는 햄스터 자신의 왼쪽 / 오른쪽.
 * cheekPuffLeft·Right, ear*, face* 는 햄스터에만 있는 이름이다.
 */
export const MORPH_NAMES = [
  'browDownLeft',
  'browDownRight',
  'browInnerUp',
  'browOuterUpLeft',
  'browOuterUpRight',
  'eyeBlinkLeft',
  'eyeBlinkRight',
  'eyeSquintLeft',
  'eyeSquintRight',
  'eyeWideLeft',
  'eyeWideRight',
  'cheekPuff',
  'cheekPuffLeft',
  'cheekPuffRight',
  'cheekSquintLeft',
  'cheekSquintRight',
  'noseSneerLeft',
  'noseSneerRight',
  'jawOpen',
  'jawLeft',
  'jawRight',
  'mouthSmileLeft',
  'mouthSmileRight',
  'mouthFrownLeft',
  'mouthFrownRight',
  'mouthStretchLeft',
  'mouthStretchRight',
  'mouthPucker',
  'mouthFunnel',
  'mouthLeft',
  'mouthRight',
  'tongueOut',
  'earDownLeft',
  'earDownRight',
  'faceSquash',
  'faceStretch',
];

const M = Object.fromEntries(MORPH_NAMES.map((name, index) => [name, index]));

/**
 * 표정 13개. 각 표정은 세부 조절값의 조합이다.
 * 이름은 Flutter 쪽 MascotExpression 의 key 와 같아야 한다.
 */
export const EXPRESSIONS = {
  happy: {
    mouthSmileLeft: 1,
    mouthSmileRight: 1,
    cheekSquintLeft: 1,
    cheekSquintRight: 1,
    eyeSquintLeft: 1,
    eyeSquintRight: 1,
    jawOpen: 0.3,
    browOuterUpLeft: 0.4,
    browOuterUpRight: 0.4,
  },
  angry: {
    browDownLeft: 1,
    browDownRight: 1,
    mouthFrownLeft: 0.9,
    mouthFrownRight: 0.9,
    noseSneerLeft: 0.8,
    noseSneerRight: 0.8,
    cheekPuff: 0.35,
    earDownLeft: 0.25,
    earDownRight: 0.25,
  },
  sad: {
    browInnerUp: 1,
    mouthFrownLeft: 1,
    mouthFrownRight: 1,
    eyeBlinkLeft: 0.25,
    eyeBlinkRight: 0.25,
    earDownLeft: 0.9,
    earDownRight: 0.9,
  },
  relaxed: {
    eyeBlinkLeft: 1,
    eyeBlinkRight: 1,
    mouthSmileLeft: 0.55,
    mouthSmileRight: 0.55,
    browOuterUpLeft: 0.3,
    browOuterUpRight: 0.3,
    earDownLeft: 0.2,
    earDownRight: 0.2,
  },
  surprised: {
    eyeWideLeft: 1,
    eyeWideRight: 1,
    browInnerUp: 0.7,
    browOuterUpLeft: 1,
    browOuterUpRight: 1,
    jawOpen: 0.4,
    mouthFunnel: 0.75,
  },
  aa: { jawOpen: 0.8 },
  ih: { jawOpen: 0.2, mouthStretchLeft: 0.8, mouthStretchRight: 0.8 },
  ou: { jawOpen: 0.3, mouthPucker: 1 },
  ee: { jawOpen: 0.4, mouthStretchLeft: 0.6, mouthStretchRight: 0.6 },
  oh: { jawOpen: 0.5, mouthFunnel: 0.8 },
  blink: { eyeBlinkLeft: 1, eyeBlinkRight: 1 },
  blinkLeft: { eyeBlinkLeft: 1 },
  blinkRight: { eyeBlinkRight: 1 },
};

const COLORS = {
  fur: '#F3B26C',
  cream: '#FFF5E6',
  blush: '#FF9D8C',
  earInner: '#F8B3A6',
  nose: '#EE877E',
  paw: '#FBD8C4',
  eye: '#2A1B18',
  line: '#7B4B33',
  mouth: '#6E2A2C',
  tongue: '#F58C8E',
  white: '#FFFFFF',
  shadow: '#3A2A1A',
};

const PI = Math.PI;
const DEG = PI / 180;
const clamp01 = (v) => (v < 0 ? 0 : v > 1 ? 1 : v);
const lerp = (a, b, t) => a + (b - a) * t;
/** a 에서 0, b 에서 1 이 되는 부드러운 계단. a > b 여도 된다. */
function smoothstep(a, b, v) {
  const t = clamp01((v - a) / (b - a));
  return t * t * (3 - 2 * t);
}

// ---------------------------------------------------------------------------
// 머리 모양
// ---------------------------------------------------------------------------

/** 머리의 반지름 [가로, 세로, 앞뒤]. 단위는 미터처럼 쓰는 임의 단위(키 ≈ 1). */
const HEAD_R = [0.36, 0.3, 0.31];

/** 방위각(az, 0 = 정면, + = 햄스터의 왼쪽)과 고도(el)로 방향을 만든다. */
function direction(az, el) {
  const c = Math.cos(el);
  return [Math.sin(az) * c, Math.sin(el), Math.cos(az) * c];
}

const CHEEK_LEFT = direction(58 * DEG, -18 * DEG);
const CHEEK_RIGHT = direction(-58 * DEG, -18 * DEG);
const MUZZLE = direction(0, -14 * DEG);
const BLUSH_LEFT = direction(43 * DEG, -11 * DEG);
const BLUSH_RIGHT = direction(-43 * DEG, -11 * DEG);

/** headPoint 가 계산 중에 쓰는 임시 방향. 매번 새로 만들지 않으려고 둔다. */
const _d = [0, 0, 0];

/** 방향 d 가 중심 c 에 가까울수록 1 에 가까운 값. spread 가 클수록 넓게 퍼진다. */
function bump(d, c, spread) {
  return Math.exp(-(1 - (d[0] * c[0] + d[1] * c[1] + d[2] * c[2])) / spread);
}

/**
 * 머리 표면의 한 점. 타원체에 볼과 주둥이를 볼록하게 더한 모양이고,
 * lift 만큼 표면에서 띄운다. 결과를 out[o..o+2] 에 쓴다.
 */
function headPoint(az, el, lift, out, o) {
  const c = Math.cos(el);
  _d[0] = Math.sin(az) * c;
  _d[1] = Math.sin(el);
  _d[2] = Math.cos(az) * c;
  const k =
    1 +
    0.105 * (bump(_d, CHEEK_LEFT, 0.27) + bump(_d, CHEEK_RIGHT, 0.27)) +
    0.075 * bump(_d, MUZZLE, 0.12);
  let x = HEAD_R[0] * _d[0] * k;
  let y = HEAD_R[1] * _d[1] * k;
  let z = HEAD_R[2] * _d[2] * k;
  if (lift !== 0) {
    // 타원체의 바깥 방향.
    const nx = _d[0] / HEAD_R[0];
    const ny = _d[1] / HEAD_R[1];
    const nz = _d[2] / HEAD_R[2];
    const n = lift / Math.hypot(nx, ny, nz);
    x += nx * n;
    y += ny * n;
    z += nz * n;
  }
  out[o] = x;
  out[o + 1] = y;
  out[o + 2] = z;
}

const _p = [0, 0, 0];
const _q = [0, 0, 0];

/**
 * 얼굴 위의 한 자리. 이목구비는 이 자리를 중심으로 한 평면 좌표(x 오른쪽,
 * y 위, 길이 단위)로 그리고, 여기서 머리 표면 위의 점으로 옮긴다.
 */
class Anchor {
  constructor(azDeg, elDeg) {
    this.az = azDeg * DEG;
    this.el = elDeg * DEG;
    // 이 자리에서 각도 1 라디안이 표면 위에서 몇 길이인지 잰다.
    const e = 0.001;
    headPoint(this.az - e, this.el, 0, _p, 0);
    headPoint(this.az + e, this.el, 0, _q, 0);
    this.perAz = Math.hypot(_q[0] - _p[0], _q[1] - _p[1], _q[2] - _p[2]) / (2 * e);
    headPoint(this.az, this.el - e, 0, _p, 0);
    headPoint(this.az, this.el + e, 0, _q, 0);
    this.perEl = Math.hypot(_q[0] - _p[0], _q[1] - _p[1], _q[2] - _p[2]) / (2 * e);
    this.center = [0, 0, 0];
    headPoint(this.az, this.el, 0, this.center, 0);
  }

  point(x, y, lift, out, o) {
    headPoint(this.az + x / this.perAz, this.el + y / this.perEl, lift, out, o);
  }
}

const ANCHORS = {
  eyeLeft: new Anchor(26, 5),
  eyeRight: new Anchor(-26, 5),
  browLeft: new Anchor(25, 22.5),
  browRight: new Anchor(-25, 22.5),
  nose: new Anchor(0, -4),
  mouth: new Anchor(0, -12.5),
  cheekLeft: new Anchor(52, -20),
  cheekRight: new Anchor(-52, -20),
  cheekTopLeft: new Anchor(31, -7),
  cheekTopRight: new Anchor(-31, -7),
  sneerLeft: new Anchor(8, -3),
  sneerRight: new Anchor(-8, -3),
};

const EYE_W = 0.043;
const EYE_H = 0.055;
/** 눈을 바깥쪽으로 살짝 기울인다. 둥근 머리 위에서는 눈 위쪽이 안으로 쏠려 보이기 때문이다. */
const EYE_TILT = 12 * DEG;
const BROW_L = 0.027;
const BROW_T = 0.0105;
const NOSE_W = 0.021;
const NOSE_H = 0.014;
/** 코를 씰룩일 때 코가 올라가는 높이. */
const NOSE_TWITCH = 0.006;
const MOUTH_W = 0.055;

// ---------------------------------------------------------------------------
// 변형: 얼굴 조절값을 "어디를 얼마나 밀지"로 바꾼다
// ---------------------------------------------------------------------------

/** 조절값 배열 W 에서 변형과 이목구비가 쓰는 값을 뽑는다. */
function faceParams(W, lookX, lookY, target) {
  const P = target;
  P.lookX = lookX;
  P.lookY = lookY;

  P.browDownL = W[M.browDownLeft];
  P.browDownR = W[M.browDownRight];
  P.browInnerUp = W[M.browInnerUp];
  P.browOuterL = W[M.browOuterUpLeft];
  P.browOuterR = W[M.browOuterUpRight];

  P.blinkL = W[M.eyeBlinkLeft];
  P.blinkR = W[M.eyeBlinkRight];
  P.squintL = W[M.eyeSquintLeft];
  P.squintR = W[M.eyeSquintRight];
  P.wideL = W[M.eyeWideLeft];
  P.wideR = W[M.eyeWideRight];

  P.smileL = W[M.mouthSmileLeft];
  P.smileR = W[M.mouthSmileRight];
  P.frownL = W[M.mouthFrownLeft];
  P.frownR = W[M.mouthFrownRight];
  P.stretchL = W[M.mouthStretchLeft];
  P.stretchR = W[M.mouthStretchRight];
  P.pucker = W[M.mouthPucker];
  P.funnel = W[M.mouthFunnel];
  P.open = W[M.jawOpen];
  P.tongueOut = W[M.tongueOut];

  P.puffL = clamp01(Math.max(W[M.cheekPuffLeft], W[M.cheekPuff]));
  P.puffR = clamp01(Math.max(W[M.cheekPuffRight], W[M.cheekPuff]));
  // 웃으면 볼이 같이 올라간다.
  P.cheekUpL = clamp01(W[M.cheekSquintLeft] + 0.45 * P.smileL);
  P.cheekUpR = clamp01(W[M.cheekSquintRight] + 0.45 * P.smileR);
  P.sneerL = W[M.noseSneerLeft];
  P.sneerR = W[M.noseSneerRight];
  P.lower = clamp01(P.open + 0.25 * P.funnel);
  P.jawSide = W[M.jawLeft] - W[M.jawRight];
  P.mouthSide = W[M.mouthLeft] - W[M.mouthRight];
  P.squash = W[M.faceSquash];
  P.stretch = W[M.faceStretch];
  P.earDownL = W[M.earDownLeft];
  P.earDownR = W[M.earDownRight];
  return P;
}

/** 피부를 움직이는 값의 이름. 여기에 없는 값은 이목구비만 바꾼다. */
const SKIN_PARAMS = [
  'lower',
  'jawSide',
  'mouthSide',
  'pucker',
  'puffL',
  'puffR',
  'cheekUpL',
  'cheekUpR',
  'sneerL',
  'sneerR',
  'squash',
  'stretch',
];

function gauss(x, y, z, c, sigma) {
  const dx = x - c[0];
  const dy = y - c[1];
  const dz = z - c[2];
  return Math.exp(-(dx * dx + dy * dy + dz * dz) / (2 * sigma * sigma));
}

const CHEEK_PUSH_LEFT = new THREE.Vector3(0.86, -0.08, 0.5).normalize().toArray();
const CHEEK_PUSH_RIGHT = new THREE.Vector3(-0.86, -0.08, 0.5).normalize().toArray();

/** 머리 기준 좌표의 점 a[o..o+2] 를 조절값 P 만큼 밀고 당긴다. */
function deform(a, o, P) {
  let x = a[o];
  let y = a[o + 1];
  let z = a[o + 2];

  if (P.lower > 0) {
    // 턱 내리기: 눈 아래부터 아래로 늘어난다.
    const s = smoothstep(0.0, -0.24, y);
    y -= 0.08 * P.lower * s;
    x *= 1 - 0.06 * P.lower * s;
  }
  if (P.jawSide !== 0) {
    x += 0.04 * P.jawSide * smoothstep(-0.03, -0.2, y) * smoothstep(-0.1, 0.15, z);
  }
  if (P.mouthSide !== 0) {
    x += 0.05 * P.mouthSide * gauss(x, y, z, ANCHORS.mouth.center, 0.13);
  }
  if (P.pucker > 0) {
    const g = P.pucker * gauss(x, y, z, ANCHORS.mouth.center, 0.11);
    z += 0.03 * g;
    x *= 1 - 0.25 * g;
  }
  if (P.puffL > 0) {
    const g = 0.085 * P.puffL * gauss(x, y, z, ANCHORS.cheekLeft.center, 0.15);
    x += CHEEK_PUSH_LEFT[0] * g;
    y += CHEEK_PUSH_LEFT[1] * g;
    z += CHEEK_PUSH_LEFT[2] * g;
  }
  if (P.puffR > 0) {
    const g = 0.085 * P.puffR * gauss(x, y, z, ANCHORS.cheekRight.center, 0.15);
    x += CHEEK_PUSH_RIGHT[0] * g;
    y += CHEEK_PUSH_RIGHT[1] * g;
    z += CHEEK_PUSH_RIGHT[2] * g;
  }
  if (P.cheekUpL > 0) {
    const g = P.cheekUpL * gauss(x, y, z, ANCHORS.cheekTopLeft.center, 0.085);
    y += 0.02 * g;
    z += 0.012 * g;
  }
  if (P.cheekUpR > 0) {
    const g = P.cheekUpR * gauss(x, y, z, ANCHORS.cheekTopRight.center, 0.085);
    y += 0.02 * g;
    z += 0.012 * g;
  }
  if (P.sneerL > 0) {
    y += 0.014 * P.sneerL * gauss(x, y, z, ANCHORS.sneerLeft.center, 0.05);
  }
  if (P.sneerR > 0) {
    y += 0.014 * P.sneerR * gauss(x, y, z, ANCHORS.sneerRight.center, 0.05);
  }
  if (P.squash > 0 || P.stretch > 0) {
    // 머리 전체를 위아래로 누르거나 늘인다. 바닥(턱 밑)을 기준으로 한다.
    const sy = 1 - 0.22 * P.squash + 0.2 * P.stretch;
    const sxz = 1 + 0.13 * P.squash - 0.08 * P.stretch;
    y = (y + HEAD_R[1]) * sy - HEAD_R[1];
    x *= sxz;
    z *= sxz;
  }

  a[o] = x;
  a[o + 1] = y;
  a[o + 2] = z;
}

// ---------------------------------------------------------------------------
// 메시 만들기
// ---------------------------------------------------------------------------

/**
 * 이음매 없는 둥근 덩어리. point(az, el, out, o) 로 표면의 점을,
 * color(az, el, out) 로 색을 받는다.
 */
function buildBlob(columns, rings, point, color) {
  const count = columns * (rings - 1) + 2;
  const positions = new Float32Array(count * 3);
  const colors = new Float32Array(count * 3);
  const rgb = [0, 0, 0];
  let v = 0;
  const put = (az, el) => {
    point(az, el, positions, v * 3);
    color(az, el, rgb);
    colors[v * 3] = rgb[0];
    colors[v * 3 + 1] = rgb[1];
    colors[v * 3 + 2] = rgb[2];
    v += 1;
  };
  put(0, -PI / 2);
  for (let j = 1; j < rings; j += 1) {
    const el = -PI / 2 + (PI * j) / rings;
    for (let i = 0; i < columns; i += 1) {
      put(-PI + (2 * PI * i) / columns, el);
    }
  }
  put(0, PI / 2);

  const indices = [];
  const ring = (j, i) => 1 + (j - 1) * columns + (i % columns);
  const top = count - 1;
  for (let i = 0; i < columns; i += 1) {
    indices.push(0, ring(1, i + 1), ring(1, i));
    indices.push(top, ring(rings - 1, i), ring(rings - 1, i + 1));
  }
  for (let j = 1; j < rings - 1; j += 1) {
    for (let i = 0; i < columns; i += 1) {
      const a = ring(j, i);
      const b = ring(j, i + 1);
      const c = ring(j + 1, i + 1);
      const d = ring(j + 1, i);
      indices.push(a, b, c, a, c, d);
    }
  }

  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.BufferAttribute(positions, 3));
  geometry.setAttribute('color', new THREE.BufferAttribute(colors, 3));
  geometry.setIndex(indices);
  geometry.computeVertexNormals();
  return geometry;
}

/** 색 문자열을 계산용 [r, g, b] 로. */
function rgbOf(hex) {
  const c = new THREE.Color(hex);
  return [c.r, c.g, c.b];
}

function mix3(a, b, t, out) {
  out[0] = lerp(a[0], b[0], t);
  out[1] = lerp(a[1], b[1], t);
  out[2] = lerp(a[2], b[2], t);
}

/**
 * 같은 재질을 쓰는 작은 격자 조각들을 한 메시에 담는다.
 * add(columns, rows) 로 조각을 만들고, 매번 set(...) 으로 꼭짓점을 다시 쓴다.
 */
class PatchLayer {
  constructor(material, lit) {
    this.material = material;
    this.lit = lit;
    this.patches = [];
    this.count = 0;
  }

  add(columns, rows) {
    const patch = { columns, rows, offset: this.count };
    this.count += columns * rows;
    this.patches.push(patch);
    return patch;
  }

  build() {
    this.positions = new Float32Array(this.count * 3);
    const indices = [];
    for (const { columns, rows, offset } of this.patches) {
      for (let j = 0; j < rows - 1; j += 1) {
        for (let i = 0; i < columns - 1; i += 1) {
          const a = offset + j * columns + i;
          const b = a + 1;
          const c = a + columns + 1;
          const d = a + columns;
          indices.push(a, b, c, a, c, d);
        }
      }
    }
    this.geometry = new THREE.BufferGeometry();
    this.attribute = new THREE.BufferAttribute(this.positions, 3);
    this.attribute.setUsage(THREE.DynamicDrawUsage);
    this.geometry.setAttribute('position', this.attribute);
    this.geometry.setIndex(indices);
    this.mesh = new THREE.Mesh(this.geometry, this.material);
    this.mesh.frustumCulled = false;
    return this.mesh;
  }

  /** 조각의 (i, j) 꼭짓점을 anchor 주변의 (x, y), 표면에서 lift 만큼 뜬 자리에 둔다. */
  set(patch, i, j, anchor, x, y, lift, P) {
    const o = (patch.offset + j * patch.columns + i) * 3;
    anchor.point(x, y, lift, this.positions, o);
    deform(this.positions, o, P);
  }

  commit() {
    this.attribute.needsUpdate = true;
    if (this.lit) this.geometry.computeVertexNormals();
  }
}

// ---------------------------------------------------------------------------
// 햄스터
// ---------------------------------------------------------------------------

/** 표면에서 띄우는 높이. 겹치는 순서대로 조금씩 높다. */
const LIFT = {
  mouth: 0.0016,
  tongue: 0.003,
  teeth: 0.0044,
  line: 0.0058,
  tongueOut: 0.0074,
  flat: 0.003,
};

export class Hamster {
  constructor() {
    /** 장면에 넣을 물체. */
    this.object = new THREE.Group();
    /** 이름으로 찾는 관절. mascot.js 가 rotation 을 바꾸고, 자리는 setShift 로 옮긴다. */
    this.joints = {};
    /**
     * 구도별로 화면에 담을 범위 (위, 아래, 너비). wide 는 운동할 때 쓴다:
     * 팔을 벌리거나 몸을 기울이거나 뛰어도 잘리지 않게 전신보다 넓다.
     */
    this.frames = {
      face: { top: 1.08, bottom: 0.33, width: 1.0 },
      bust: { top: 1.1, bottom: 0.12, width: 1.08 },
      full: { top: 1.16, bottom: -0.05, width: 1.02 },
      wide: { top: 1.25, bottom: -0.05, width: 1.26 },
    };

    this._disposables = [];
    this._params = {};
    this._lastWeights = new Float32Array(MORPH_NAMES.length).fill(-1);
    this._lastSkin = new Float32Array(SKIN_PARAMS.length).fill(NaN);
    this._lastLook = [NaN, NaN, NaN];
    this._earDown = [0, 0];

    this._buildMaterials();
    this._buildBody();
    this._buildHead();
    this._buildFace();
    this.setEars(0, 0);
    this.setBreath(0);
    this.applyFace(new Float32Array(MORPH_NAMES.length), 0, 0, 0);
  }

  _track(item) {
    this._disposables.push(item);
    return item;
  }

  _buildMaterials() {
    const lambert = (color) =>
      this._track(new THREE.MeshLambertMaterial({ color: new THREE.Color(color) }));
    const flat = (color) =>
      this._track(
        new THREE.MeshBasicMaterial({ color: new THREE.Color(color), side: THREE.DoubleSide }),
      );
    this.materials = {
      skin: this._track(new THREE.MeshLambertMaterial({ vertexColors: true })),
      fur: lambert(COLORS.fur),
      cream: lambert(COLORS.cream),
      earInner: lambert(COLORS.earInner),
      paw: lambert(COLORS.paw),
      eye: this._track(
        new THREE.MeshStandardMaterial({
          color: new THREE.Color(COLORS.eye),
          roughness: 0.22,
          metalness: 0,
          side: THREE.DoubleSide,
        }),
      ),
      nose: this._track(
        new THREE.MeshStandardMaterial({
          color: new THREE.Color(COLORS.nose),
          roughness: 0.4,
          metalness: 0,
          side: THREE.DoubleSide,
        }),
      ),
      white: flat(COLORS.white),
      line: flat(COLORS.line),
      mouth: flat(COLORS.mouth),
      tongue: flat(COLORS.tongue),
    };
  }

  _joint(name, parent, x, y, z) {
    const joint = new THREE.Group();
    joint.name = name;
    joint.position.set(x, y, z);
    // 원래 자리. setShift 가 여기서부터 옮긴다.
    joint.userData.base = [x, y, z];
    parent.add(joint);
    this.joints[name] = joint;
    return joint;
  }

  _mesh(geometry, material, parent) {
    const mesh = new THREE.Mesh(this._track(geometry), material);
    parent.add(mesh);
    return mesh;
  }

  _buildBody() {
    const fur = rgbOf(COLORS.fur);
    const cream = rgbOf(COLORS.cream);
    const belly = direction(0, -12 * DEG);

    // 발밑 그림자: 가운데가 진하고 가장자리로 갈수록 투명하다.
    const shadow = new THREE.BufferGeometry();
    const shadowSteps = 32;
    const shadowPositions = [0, 0, 0];
    const shadowColors = [...rgbOf(COLORS.shadow), 0.2];
    const shadowIndex = [];
    for (let i = 0; i < shadowSteps; i += 1) {
      const a = (2 * PI * i) / shadowSteps;
      shadowPositions.push(Math.sin(a) * 0.34, 0, Math.cos(a) * 0.27);
      shadowColors.push(...rgbOf(COLORS.shadow), 0);
      shadowIndex.push(0, 1 + i, 1 + ((i + 1) % shadowSteps));
    }
    shadow.setAttribute('position', new THREE.Float32BufferAttribute(shadowPositions, 3));
    shadow.setAttribute('color', new THREE.Float32BufferAttribute(shadowColors, 4));
    shadow.setIndex(shadowIndex);
    const shadowMesh = this._mesh(
      shadow,
      this._track(
        new THREE.MeshBasicMaterial({
          vertexColors: true,
          transparent: true,
          depthWrite: false,
          side: THREE.DoubleSide,
        }),
      ),
      this.object,
    );
    shadowMesh.position.y = 0.002;
    this._shadow = shadowMesh;

    // root: 통통 뛰기와 눌림을 받는다. 발은 여기에 붙어 바닥에 남는다.
    const root = new THREE.Group();
    this.object.add(root);
    this._root = root;

    // 발도 관절이다. 팔 벌려 뛰기처럼 발을 벌릴 때 자리를 옮긴다.
    const footGeometry = new THREE.SphereGeometry(1, 22, 14);
    for (const side of [1, -1]) {
      const joint = this._joint(side > 0 ? 'leftFoot' : 'rightFoot', root, side * 0.125, 0.036, 0.1);
      const foot = this._mesh(footGeometry, this.materials.paw, joint);
      foot.scale.set(0.078, 0.04, 0.105);
      foot.rotation.y = side * 0.25;
    }

    const hips = this._joint('hips', root, 0, 0.1, 0);
    const body = this._mesh(
      buildBlob(
        40,
        24,
        (az, el, out, o) => {
          const d = direction(az, el);
          // 아래가 넓은 달걀 모양.
          const wide = 1 - 0.15 * d[1];
          out[o] = 0.265 * d[0] * wide;
          out[o + 1] = 0.27 * d[1];
          out[o + 2] = 0.235 * d[2] * wide;
        },
        (az, el, out) => {
          const d = direction(az, el);
          const t = clamp01(1.25 * bump(d, belly, 0.3) + smoothstep(-0.55, -0.9, d[1]));
          mix3(fur, cream, smoothstep(0.35, 0.75, t), out);
        },
      ),
      this.materials.skin,
      hips,
    );
    body.position.set(0, 0.175, 0);
    this._body = body;

    const tail = this._mesh(new THREE.SphereGeometry(0.045, 14, 10), this.materials.cream, hips);
    tail.position.set(0, 0.03, -0.25);

    const spine = this._joint('spine', hips, 0, 0.15, 0);
    const chest = this._joint('chest', spine, 0, 0.13, 0);

    for (const side of [1, -1]) {
      const name = side > 0 ? 'left' : 'right';
      const shoulder = this._joint(`${name}Shoulder`, chest, side * 0.2, 0.045, 0.06);
      const upper = this._joint(`${name}UpperArm`, shoulder, 0, 0, 0);
      const upperGeometry = new THREE.CapsuleGeometry(0.058, 0.115, 8, 18);
      upperGeometry.rotateZ(PI / 2);
      upperGeometry.translate(side * 0.0575, 0, 0);
      this._mesh(upperGeometry, this.materials.fur, upper);

      const lower = this._joint(`${name}LowerArm`, upper, side * 0.13, 0, 0);
      const lowerGeometry = new THREE.CapsuleGeometry(0.052, 0.085, 8, 18);
      lowerGeometry.rotateZ(PI / 2);
      lowerGeometry.translate(side * 0.0425, 0, 0);
      this._mesh(lowerGeometry, this.materials.fur, lower);

      const paw = this._mesh(new THREE.SphereGeometry(0.056, 22, 16), this.materials.paw, lower);
      paw.position.set(side * 0.12, 0, 0);
    }

    const neck = this._joint('neck', chest, 0, 0.12, 0);
    this._joint('head', neck, 0, 0.02, 0);
  }

  _buildHead() {
    const fur = rgbOf(COLORS.fur);
    const cream = rgbOf(COLORS.cream);
    const blush = rgbOf(COLORS.blush);
    const head = this.joints.head;

    // 머리 중심은 목 관절보다 위에 있다.
    const skull = new THREE.Group();
    skull.position.set(0, 0.14, 0.02);
    head.add(skull);
    this._skull = skull;

    const geometry = buildBlob(
      96,
      58,
      (az, el, out, o) => headPoint(az, el, 0, out, o),
      (az, el, out) => {
        const d = direction(az, el);
        // 주둥이와 볼, 턱 밑은 크림색.
        const muzzle = bump(d, MUZZLE, 0.2);
        const cheeks = 0.85 * (bump(d, CHEEK_LEFT, 0.16) + bump(d, CHEEK_RIGHT, 0.16));
        const under = smoothstep(-0.25, -0.6, d[1]) * smoothstep(-0.5, 0.1, d[2]);
        const t = smoothstep(0.38, 0.66, clamp01(muzzle + cheeks + under));
        mix3(fur, cream, t, out);
        const pink = 0.55 * clamp01(bump(d, BLUSH_LEFT, 0.012) + bump(d, BLUSH_RIGHT, 0.012));
        mix3(out, blush, pink, out);
      },
    );
    this._skinBase = geometry.attributes.position.array.slice();
    geometry.attributes.position.setUsage(THREE.DynamicDrawUsage);
    this._skin = this._mesh(geometry, this.materials.skin, skull);
    this._skin.frustumCulled = false;

    // 귀: 납작한 공 두 겹. 관절은 귀가 머리에 붙는 자리.
    this._ears = [];
    for (const side of [1, -1]) {
      const name = side > 0 ? 'leftEar' : 'rightEar';
      const base = [side * 0.2, 0.215, -0.02];
      const ear = this._joint(name, skull, base[0], base[1], base[2]);
      const outerGeometry = new THREE.SphereGeometry(0.108, 32, 20);
      outerGeometry.scale(1, 1, 0.42);
      outerGeometry.translate(0, 0.075, 0);
      this._mesh(outerGeometry, this.materials.fur, ear);
      const innerGeometry = new THREE.SphereGeometry(0.07, 28, 16);
      innerGeometry.scale(1, 1, 0.34);
      innerGeometry.translate(0, 0.068, 0.03);
      this._mesh(innerGeometry, this.materials.earInner, ear);
      this._ears.push({ joint: ear, side, base });
    }
  }

  _buildFace() {
    const skull = this._skull;
    const layer = (material, lit = false) => new PatchLayer(material, lit);

    this._eyeLayer = layer(this.materials.eye, true);
    this._eyes = [
      { side: 1, anchor: ANCHORS.eyeLeft, patch: this._eyeLayer.add(17, 9) },
      { side: -1, anchor: ANCHORS.eyeRight, patch: this._eyeLayer.add(17, 9) },
    ];

    this._whiteLayer = layer(this.materials.white);
    for (const eye of this._eyes) {
      eye.shineBig = this._whiteLayer.add(25, 2);
      eye.shineSmall = this._whiteLayer.add(17, 2);
    }
    this._teeth = [this._whiteLayer.add(5, 2), this._whiteLayer.add(5, 2)];

    this._lineLayer = layer(this.materials.line);
    this._brows = [
      { side: 1, anchor: ANCHORS.browLeft, patch: this._lineLayer.add(11, 3) },
      { side: -1, anchor: ANCHORS.browRight, patch: this._lineLayer.add(11, 3) },
    ];
    this._upperLip = this._lineLayer.add(33, 2);
    this._lowerLip = this._lineLayer.add(25, 2);
    this._philtrum = this._lineLayer.add(2, 3);

    this._noseLayer = layer(this.materials.nose, true);
    this._nose = this._noseLayer.add(11, 7);

    this._mouthLayer = layer(this.materials.mouth);
    this._mouth = this._mouthLayer.add(25, 7);

    this._tongueLayer = layer(this.materials.tongue);
    this._tongue = this._tongueLayer.add(15, 4);
    this._tongueTip = this._tongueLayer.add(13, 4);

    this._layers = [
      this._mouthLayer,
      this._tongueLayer,
      this._whiteLayer,
      this._lineLayer,
      this._eyeLayer,
      this._noseLayer,
    ];
    for (const item of this._layers) {
      skull.add(item.build());
      this._track(item.geometry);
    }
  }

  // ---- mascot.js 가 부르는 함수 ----

  /** 숨쉬기. breath 는 -1~1. */
  setBreath(breath) {
    this._body.scale.set(1 + 0.018 * breath, 1 + 0.012 * breath, 1 + 0.03 * breath);
  }

  /** 뛰어오른 높이와 눌림(+ 는 납작, - 는 길쭉). */
  setBounce(lift, squash) {
    this._root.position.y = lift;
    this._root.scale.set(1 + 0.5 * squash, 1 - squash, 1 + 0.5 * squash);
    // 높이 뜰수록 그림자가 작고 옅어진다.
    const s = 1 - Math.min(lift * 2.5, 0.4);
    this._shadow.scale.set(s, 1, s);
  }

  /** 관절을 원래 자리에서 (x, y, z) 만큼 옮긴다. 0, 0, 0 이면 원래 자리. */
  setShift(name, x, y, z) {
    const joint = this.joints[name];
    if (!joint) return;
    const base = joint.userData.base;
    joint.position.set(base[0] + x, base[1] + y, base[2] + z);
  }

  /** 귀 까딱임. 값은 0~1. 귀가 앞으로 접히면서 안쪽으로 선다. */
  setEars(left, right) {
    for (const { joint, side } of this._ears) {
      const twitch = side > 0 ? left : right;
      const down = side > 0 ? this._earDown[0] : this._earDown[1];
      joint.rotation.set(
        0.3 * twitch + 0.3 * down,
        0,
        -side * (0.42 + 0.8 * down - 0.24 * twitch),
      );
      joint.scale.setScalar(1 - 0.08 * down);
    }
  }

  /**
   * 얼굴을 조절값 W(MORPH_NAMES 순서, 0~1), 시선(-1~1), 코 씰룩임(0~1)에 맞춘다.
   * 지난번과 달라진 것이 없으면 아무것도 하지 않는다. 피부는 피부를 움직이는
   * 값이 바뀌었을 때만 다시 계산한다(눈 깜빡임에는 피부가 그대로다).
   */
  applyFace(W, lookX, lookY, noseTwitch) {
    let changed = false;
    for (let i = 0; i < W.length; i += 1) {
      if (Math.abs(W[i] - this._lastWeights[i]) > 0.0015) {
        changed = true;
        break;
      }
    }
    const lookChanged =
      !(Math.abs(lookX - this._lastLook[0]) < 0.004) ||
      !(Math.abs(lookY - this._lastLook[1]) < 0.004) ||
      !(Math.abs(noseTwitch - this._lastLook[2]) < 0.004);
    if (!changed && !lookChanged) return false;

    const P = faceParams(W, lookX, lookY, this._params);
    P.noseTwitch = noseTwitch;
    if (changed) {
      this._lastWeights.set(W);
      this._earDown[0] = P.earDownL;
      this._earDown[1] = P.earDownR;
      let skinChanged = false;
      for (let i = 0; i < SKIN_PARAMS.length; i += 1) {
        const value = P[SKIN_PARAMS[i]];
        if (!(Math.abs(value - this._lastSkin[i]) < 0.0015)) skinChanged = true;
      }
      if (skinChanged) {
        for (let i = 0; i < SKIN_PARAMS.length; i += 1) {
          this._lastSkin[i] = P[SKIN_PARAMS[i]];
        }
        this._deformSkin(P);
        // 귀가 붙은 자리도 머리와 같이 움직인다.
        for (const { joint, base } of this._ears) {
          _p[0] = base[0];
          _p[1] = base[1];
          _p[2] = base[2];
          deform(_p, 0, P);
          joint.position.set(_p[0], _p[1], _p[2]);
        }
      }
    }
    this._lastLook[0] = lookX;
    this._lastLook[1] = lookY;
    this._lastLook[2] = noseTwitch;

    for (const eye of this._eyes) this._shapeEye(eye, P);
    for (const brow of this._brows) this._shapeBrow(brow, P);
    this._shapeNose(P);
    this._shapeMouth(P);
    for (const item of this._layers) item.commit();
    return true;
  }

  _deformSkin(P) {
    const geometry = this._skin.geometry;
    const attribute = geometry.attributes.position;
    const positions = attribute.array;
    positions.set(this._skinBase);
    for (let o = 0; o < positions.length; o += 3) deform(positions, o, P);
    attribute.needsUpdate = true;

    // 꼭짓점마다 주변 삼각형의 방향을 더해서 빛을 받는 방향(법선)을 다시 구한다.
    // geometry.computeVertexNormals() 와 같은 결과이고, 배열만 써서 더 빠르다.
    const normals = geometry.attributes.normal.array;
    const index = geometry.index.array;
    normals.fill(0);
    for (let t = 0; t < index.length; t += 3) {
      const a = index[t] * 3;
      const b = index[t + 1] * 3;
      const c = index[t + 2] * 3;
      const ux = positions[c] - positions[b];
      const uy = positions[c + 1] - positions[b + 1];
      const uz = positions[c + 2] - positions[b + 2];
      const vx = positions[a] - positions[b];
      const vy = positions[a + 1] - positions[b + 1];
      const vz = positions[a + 2] - positions[b + 2];
      const nx = uy * vz - uz * vy;
      const ny = uz * vx - ux * vz;
      const nz = ux * vy - uy * vx;
      normals[a] += nx;
      normals[a + 1] += ny;
      normals[a + 2] += nz;
      normals[b] += nx;
      normals[b + 1] += ny;
      normals[b + 2] += nz;
      normals[c] += nx;
      normals[c + 1] += ny;
      normals[c + 2] += nz;
    }
    for (let o = 0; o < normals.length; o += 3) {
      const length = Math.hypot(normals[o], normals[o + 1], normals[o + 2]) || 1;
      normals[o] /= length;
      normals[o + 1] /= length;
      normals[o + 2] /= length;
    }
    geometry.attributes.normal.needsUpdate = true;
  }

  _shapeEye(eye, P) {
    const { side, anchor, patch } = eye;
    const left = side > 0;
    const blink = left ? P.blinkL : P.blinkR;
    const squint = left ? P.squintL : P.squintR;
    const wide = left ? P.wideL : P.wideR;
    const browDown = left ? P.browDownL : P.browDownR;

    // close: 얼마나 감겼나. 깜빡임은 아래로 휜 선(⌣), 웃는 눈은 위로 휜 선(∩)이 된다.
    const close = clamp01(Math.max(blink, squint));
    const arch = squint / (blink + squint + 1e-6);
    const halfW = EYE_W * (1 + 0.08 * wide) * (1 + 0.14 * close);
    const halfH = EYE_H * (1 + 0.22 * wide);
    const cx = P.lookX * 0.012;
    const cy = P.lookY * 0.009;
    const cos = Math.cos(-side * EYE_TILT);
    const sin = Math.sin(-side * EYE_TILT);
    const columns = patch.columns;
    const rows = patch.rows;
    // 깜빡일 때는 윗눈꺼풀이 먼저 내려오고, 웃을 때는 아랫눈꺼풀이 먼저 올라온다.
    const lidT = Math.pow(close, 1 + arch);
    const floorT = Math.pow(close, 2 - 1.2 * arch);

    for (let i = 0; i < columns; i += 1) {
      const u = -Math.cos((PI * i) / (columns - 1));
      const r = Math.sqrt(Math.max(0, 1 - u * u));
      // 눈썹을 찌푸리면 눈 안쪽 위가, 눈썹 안쪽을 올리면 바깥쪽 위가 깎인다.
      const inner = (1 - side * u) / 2;
      const cut =
        0.5 * browDown * smoothstep(0.25, 1, inner) +
        0.32 * P.browInnerUp * smoothstep(0.25, 1, 1 - inner);
      const openTop = halfH * r * (1 - cut);
      const openBottom = -halfH * r;
      const line = lerp(
        -0.3 * halfH + 0.012 * u * u,
        -0.26 * halfH + 0.027 * (1 - u * u),
        arch,
      );
      const thick = 0.0078 * Math.pow(r, 0.35);
      const top = Math.min(openTop, lerp(1.02 * halfH, line + thick, lidT));
      const bottom = Math.min(top, Math.max(openBottom, lerp(-1.02 * halfH, line - thick, floorT)));
      for (let j = 0; j < rows; j += 1) {
        const v = j / (rows - 1);
        const dome = (1 - close) * 0.02 * r * r * Math.pow(4 * v * (1 - v), 0.8);
        const ex = u * halfW;
        const ey = lerp(bottom, top, v);
        this._eyeLayer.set(
          patch, i, j, anchor,
          cx + ex * cos - ey * sin, cy + ex * sin + ey * cos, LIFT.flat + dome, P,
        );
      }
    }

    // 눈 반짝임: 눈이 감기면 작아져서 사라진다.
    const open = smoothstep(0.2, 0.65, 1 - close);
    const shineLift = LIFT.flat + 0.02 * (1 - close) + 0.0025;
    // 반짝임의 자리도 눈과 같이 기울인다.
    const bigX = -0.24 * halfW;
    const bigY = 0.35 * halfH;
    const smallX = 0.3 * halfW;
    const smallY = -0.34 * halfH;
    this._disc(
      this._whiteLayer, eye.shineBig, anchor,
      cx + bigX * cos - bigY * sin, cy + bigX * sin + bigY * cos,
      0.0135 * open * (1 + 0.15 * wide), shineLift, P,
    );
    this._disc(
      this._whiteLayer, eye.shineSmall, anchor,
      cx + smallX * cos - smallY * sin, cy + smallX * sin + smallY * cos,
      0.0065 * open, shineLift, P,
    );
  }

  /** 작은 원. 격자의 첫 줄은 가운데 한 점, 둘째 줄은 테두리. */
  _disc(layer, patch, anchor, x, y, radius, lift, P) {
    const columns = patch.columns;
    for (let i = 0; i < columns; i += 1) {
      const a = (2 * PI * i) / (columns - 1);
      layer.set(patch, i, 0, anchor, x, y, lift, P);
      layer.set(patch, i, 1, anchor, x + Math.cos(a) * radius, y + Math.sin(a) * radius, lift, P);
    }
  }

  _shapeBrow(brow, P) {
    const { side, anchor, patch } = brow;
    const left = side > 0;
    const down = left ? P.browDownL : P.browDownR;
    const outer = left ? P.browOuterL : P.browOuterR;
    const wide = left ? P.wideL : P.wideR;
    const squint = left ? P.squintL : P.squintR;
    const inner = P.browInnerUp;

    const dy = 0.018 * (0.6 * outer + 0.7 * inner) - 0.015 * down + 0.008 * wide - 0.003 * squint;
    const dx = -side * 0.007 * down;
    // + 각도는 안쪽 끝이 내려간다(화난 눈썹).
    const angle = side * (-0.1 + 0.52 * down - 0.45 * inner + 0.12 * outer);
    const cos = Math.cos(angle);
    const sin = Math.sin(angle);
    const { columns, rows } = patch;
    for (let i = 0; i < columns; i += 1) {
      const a = -Math.cos((PI * i) / (columns - 1));
      const round = Math.pow(Math.max(0, 1 - a * a), 0.4);
      for (let j = 0; j < rows; j += 1) {
        const b = j - 1;
        const lx = a * BROW_L;
        const ly = b * BROW_T * round + 0.004 * (1 - a * a);
        this._lineLayer.set(
          patch, i, j, anchor,
          lx * cos - ly * sin + dx, lx * sin + ly * cos + dy, LIFT.flat + 0.001, P,
        );
      }
    }
  }

  _shapeNose(P) {
    const patch = this._nose;
    const { columns, rows } = patch;
    const up = NOSE_TWITCH * P.noseTwitch;
    for (let i = 0; i < columns; i += 1) {
      const u = -Math.cos((PI * i) / (columns - 1));
      const r = Math.sqrt(Math.max(0, 1 - u * u));
      // 위가 넓고 아래가 좁은 둥근 세모.
      const top = 0.8 * NOSE_H * Math.pow(r, 0.7);
      const bottom = -NOSE_H * r * (1 - 0.3 * Math.abs(u));
      for (let j = 0; j < rows; j += 1) {
        const v = j / (rows - 1);
        const dome = 0.012 * r * r * 4 * v * (1 - v);
        this._noseLayer.set(
          patch, i, j, ANCHORS.nose, u * NOSE_W, up + lerp(bottom, top, v), LIFT.flat + dome, P,
        );
      }
    }
  }

  _shapeMouth(P) {
    const anchor = ANCHORS.mouth;
    const round = clamp01(P.pucker + P.funnel);
    const halfL =
      MOUTH_W * (1 + 0.3 * P.stretchL + 0.22 * P.smileL - 0.5 * P.pucker - 0.32 * P.funnel);
    const halfR =
      MOUTH_W * (1 + 0.3 * P.stretchR + 0.22 * P.smileR - 0.5 * P.pucker - 0.32 * P.funnel);
    const liftL = 0.03 * P.smileL - 0.024 * P.frownL;
    const liftR = 0.03 * P.smileR - 0.024 * P.frownR;
    // 다문 입은 "ω" 모양. 벌리거나 오므릴수록 펴진다.
    const depth = 0.02 * (1 - 0.75 * P.open) * (1 - 0.9 * round);
    const height = 0.08 * P.open + 0.024 * P.funnel + 0.01 * P.pucker + 0.012 * P.tongueOut;

    const xOf = (u) => (u >= 0 ? u * halfL : u * halfR);
    const upper = (u) => {
      const a = Math.abs(u);
      return (
        -depth * Math.sin(PI * a) +
        (u >= 0 ? liftL : liftR) * Math.pow(a, 1.7) +
        0.012 * round * (1 - u * u)
      );
    };
    const bowl = (u) => Math.pow(Math.max(0, 1 - u * u), 0.6);
    const lower = (u) => upper(u) - height * bowl(u);

    // 입 안
    {
      const { columns, rows } = this._mouth;
      for (let i = 0; i < columns; i += 1) {
        const u = -1 + (2 * i) / (columns - 1);
        const top = upper(u);
        const bottom = lower(u);
        for (let j = 0; j < rows; j += 1) {
          const t = j / (rows - 1);
          this._mouthLayer.set(
            this._mouth, i, j, anchor, xOf(u), lerp(bottom, top, t), LIFT.mouth, P,
          );
        }
      }
    }

    // 혀: 입 안 아래쪽의 둥근 언덕
    {
      const { columns, rows } = this._tongue;
      for (let i = 0; i < columns; i += 1) {
        const s = -1 + (2 * i) / (columns - 1);
        const u = 0.72 * s;
        const bottom = lower(u);
        const top = Math.min(
          upper(u),
          bottom + 0.58 * height * Math.sqrt(Math.max(0, 1 - s * s)),
        );
        for (let j = 0; j < rows; j += 1) {
          const t = j / (rows - 1);
          this._tongueLayer.set(
            this._tongue, i, j, anchor, xOf(u), lerp(bottom, Math.max(bottom, top), t),
            LIFT.tongue, P,
          );
        }
      }
    }

    // 앞니 두 개: 입이 벌어진 만큼만 보인다.
    this._teeth.forEach((patch, index) => {
      const sign = index === 0 ? 1 : -1;
      const { columns } = patch;
      for (let i = 0; i < columns; i += 1) {
        const s = i / (columns - 1);
        const u = sign * lerp(0.035, 0.3, s);
        const top = upper(u);
        const gap = top - lower(u);
        const edge = 1 - 0.35 * Math.pow(Math.abs(2 * s - 1), 3);
        const length = Math.min(0.02 * edge, 0.5 * gap);
        this._whiteLayer.set(patch, i, 0, anchor, xOf(u), top - length, LIFT.teeth, P);
        this._whiteLayer.set(patch, i, 1, anchor, xOf(u), top, LIFT.teeth, P);
      }
    });

    // 윗입술 선과 아랫입술 선
    this._ribbon(this._upperLip, anchor, xOf, upper, () => 0.0075, P);
    const lowerThick = 0.0055 * smoothstep(0.002, 0.012, height);
    this._ribbon(this._lowerLip, anchor, xOf, lower, () => lowerThick, P);

    // 인중: 코 밑에서 윗입술 가운데까지
    {
      const noseY = (ANCHORS.nose.el - anchor.el) * anchor.perEl;
      const noseBottom = Math.max(
        noseY - NOSE_H + NOSE_TWITCH * P.noseTwitch,
        upper(0) + 0.004,
      );
      for (let j = 0; j < 3; j += 1) {
        const y = lerp(upper(0), noseBottom, j / 2);
        this._lineLayer.set(this._philtrum, 0, j, anchor, -0.0032, y, LIFT.line, P);
        this._lineLayer.set(this._philtrum, 1, j, anchor, 0.0032, y, LIFT.line, P);
      }
    }

    // 메롱: 아랫입술 밖으로 나온 혀
    {
      const { columns, rows } = this._tongueTip;
      const out = 0.036 * P.tongueOut;
      for (let i = 0; i < columns; i += 1) {
        const s = -1 + (2 * i) / (columns - 1);
        const u = 0.45 * s;
        const top = lower(u) + Math.min(0.004, out);
        const bottom = lower(u) - out * Math.pow(Math.max(0, 1 - s * s), 0.45);
        for (let j = 0; j < rows; j += 1) {
          const t = j / (rows - 1);
          this._tongueLayer.set(
            this._tongueTip, i, j, anchor, xOf(u), lerp(bottom, top, t), LIFT.tongueOut, P,
          );
        }
      }
    }
  }

  /** 곡선 y = curve(u), u = -1~1 을 따라가는 가는 띠. 양 끝은 가늘어진다. */
  _ribbon(patch, anchor, xOf, curve, thickness, P) {
    const columns = patch.columns;
    const e = 0.02;
    for (let i = 0; i < columns; i += 1) {
      const u = -1 + (2 * i) / (columns - 1);
      const x = xOf(u);
      const y = curve(u);
      const u0 = Math.max(-1, u - e);
      const u1 = Math.min(1, u + e);
      const tx = xOf(u1) - xOf(u0);
      const ty = curve(u1) - curve(u0);
      const length = Math.hypot(tx, ty) || 1;
      const half = 0.5 * thickness(u) * Math.pow(Math.max(0, 1 - Math.pow(u, 6)), 0.5);
      const nx = (-ty / length) * half;
      const ny = (tx / length) * half;
      this._lineLayer.set(patch, i, 0, anchor, x - nx, y - ny, LIFT.line, P);
      this._lineLayer.set(patch, i, 1, anchor, x + nx, y + ny, LIFT.line, P);
    }
  }

  dispose() {
    for (const item of this._disposables) item.dispose();
    this._disposables.length = 0;
  }
}
