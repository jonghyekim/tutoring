// Tugether 마스코트: 햄스터를 Three.js 로 그리고 움직인다.
//
// 이 파일은 Flutter 앱이 필요할 때만 불러온다
// (lib/features/mascot/presentation/services/mascot_engine_web.dart).
// 'three' 라는 이름은 web/index.html 의 importmap 이 vendor/ 폴더로 연결한다.
// 햄스터의 생김새와 얼굴 조절값은 hamster.js 에, 따라 하기 운동은
// exercises.js 에 있다.
//
// 바깥에서 쓰는 함수는 mountMascot() 하나다. 돌려주는 객체로 표정, 시선,
// 몸짓, 운동을 바꾸고 dispose() 로 정리한다.

import * as THREE from 'three';
import { EXERCISES } from './exercises.js';
import { EXPRESSIONS, Hamster, MORPH_NAMES } from './hamster.js';

/** 표정 값이 목표를 따라가는 빠르기 (1/초). 클수록 빨리 바뀐다. */
const FACE_SPEED = 14;
/** 시선이 목표를 따라가는 빠르기 (1/초). */
const LOOK_SPEED = 7;
/** 화면 구도가 바뀌는 빠르기 (1/초). */
const CAMERA_SPEED = 5;
/** 포인터가 이만큼(초) 멈춰 있으면 다시 정면을 본다. */
const LOOK_IDLE_SECONDS = 3;
/** 운동의 준비 자세로 들어가는 시간이자, 끝나고 서 있는 자세로 돌아오는 시간 (초). */
const EXERCISE_LEAD_SECONDS = 0.5;

/**
 * 기본 자세. 팔은 옆으로 뻗은 상태가 0 이고, 여기서 내려서 앞으로 모은다.
 * 값은 [x, y, z] 회전(라디안).
 */
const REST_POSE = {
  leftUpperArm: [-0.35, 0, -1.2],
  rightUpperArm: [-0.35, 0, 1.2],
  leftLowerArm: [0, -0.9, 0],
  rightLowerArm: [0, 0.9, 0],
};

/** 0→1 구간에서 올라갔다가 유지하고 내려오는 곡선. 몸짓의 시작과 끝을 부드럽게 한다. */
function envelope(p, edge = 0.2) {
  const smooth = (v) => v * v * (3 - 2 * v);
  if (p < edge) return smooth(p / edge);
  if (p > 1 - edge) return smooth((1 - p) / edge);
  return 1;
}

/**
 * 몸짓 목록. 각 몸짓은 진행도 p(0~1)를 받아 자세에 회전을 더한다.
 * pose.add(관절 이름, x, y, z), pose.lift(높이), pose.squash(눌림) 을 쓴다.
 */
const GESTURES = {
  nod: {
    seconds: 1.1,
    apply(p, pose) {
      const e = envelope(p, 0.15);
      const swing = Math.sin(p * Math.PI * 4);
      pose.add('head', swing * 0.24 * e, 0, 0);
      pose.add('neck', swing * 0.06 * e, 0, 0);
      pose.squash(Math.max(0, swing) * 0.025 * e);
    },
  },
  shake: {
    seconds: 1.2,
    apply(p, pose) {
      const e = envelope(p, 0.15);
      const swing = Math.sin(p * Math.PI * 4);
      pose.add('head', 0, swing * 0.34 * e, 0);
      pose.add('hips', 0, swing * 0.08 * e, 0);
    },
  },
  wave: {
    seconds: 2.2,
    apply(p, pose) {
      const e = envelope(p, 0.2);
      const swing = Math.sin(p * Math.PI * 8);
      // 오른팔을 옆으로 들어 올리고 아래팔을 흔든다.
      pose.add('rightUpperArm', 0.4 * e, 0, (-1.5 + 0.1 * swing) * e);
      pose.add('rightLowerArm', 0, -0.6 * e, (-0.8 + 0.45 * swing) * e);
      pose.add('head', 0, 0, -0.12 * e);
      pose.add('spine', 0, 0, -0.07 * e);
    },
  },
  cheer: {
    seconds: 1.8,
    apply(p, pose) {
      const e = envelope(p, 0.18);
      const hop = Math.sin(p * Math.PI * 4);
      const up = Math.max(0, hop);
      // 두 팔을 옆으로 번쩍 들고 두 번 뛴다. 땅에 닿을 때 살짝 눌린다.
      pose.add('leftUpperArm', 0.45 * e, 0, (1.7 + 0.15 * up) * e);
      pose.add('rightUpperArm', 0.45 * e, 0, -(1.7 + 0.15 * up) * e);
      pose.add('leftLowerArm', 0, 0.55 * e, 0.3 * up * e);
      pose.add('rightLowerArm', 0, -0.55 * e, -0.3 * up * e);
      pose.add('head', -0.1 * e, 0, 0);
      pose.lift(0.05 * up * e);
      pose.squash((Math.max(0, -hop) * 0.07 - up * 0.04) * e);
    },
  },
};

/** 한 프레임의 자세를 모았다가 한 번에 관절에 쓴다. */
class Pose {
  constructor() {
    this.rotations = new Map();
    this.shifts = new Map();
    this.liftY = 0;
    this.squashAmount = 0;
  }

  reset() {
    this.rotations.clear();
    this.shifts.clear();
    this.liftY = 0;
    this.squashAmount = 0;
    for (const [joint, r] of Object.entries(REST_POSE)) {
      this.rotations.set(joint, [r[0], r[1], r[2]]);
    }
  }

  add(joint, x, y, z) {
    const r = this.rotations.get(joint);
    if (r) {
      r[0] += x;
      r[1] += y;
      r[2] += z;
    } else {
      this.rotations.set(joint, [x, y, z]);
    }
  }

  /**
   * 관절을 정해진 각도 쪽으로 돌린다. weight 가 1 이면 딱 그 각도가 되고,
   * 0 이면 그대로 둔다.
   */
  aim(joint, x, y, z, weight = 1) {
    let r = this.rotations.get(joint);
    if (!r) {
      r = [0, 0, 0];
      this.rotations.set(joint, r);
    }
    r[0] += (x - r[0]) * weight;
    r[1] += (y - r[1]) * weight;
    r[2] += (z - r[2]) * weight;
  }

  /** 관절의 자리를 원래 자리에서 옮긴다. */
  shift(joint, x, y, z) {
    const s = this.shifts.get(joint);
    if (s) {
      s[0] += x;
      s[1] += y;
      s[2] += z;
    } else {
      this.shifts.set(joint, [x, y, z]);
    }
  }

  lift(y) {
    this.liftY += y;
  }

  /** + 는 납작하게, - 는 길쭉하게. */
  squash(amount) {
    this.squashAmount += amount;
  }
}

/**
 * 운동(exercises.js)이 몸과 얼굴을 움직일 때 쓰는 손잡이.
 *
 * 모든 값은 weight(0~1)만큼만 반영된다. mascot.js 가 운동의 처음과 끝에
 * weight 를 천천히 바꿔서, 서 있는 자세와 운동 자세가 부드럽게 이어진다.
 */
class ExerciseBody {
  constructor(pose, morphs) {
    this.pose = pose;
    this.morphs = morphs;
    this.weight = 1;
    this.lookX = 0;
    this.lookY = 0;
  }

  /** 새 프레임을 시작한다. 얼굴 값과 시선은 프레임마다 다시 정한다. */
  begin(weight) {
    this.weight = weight;
    this.lookX = 0;
    this.lookY = 0;
    this.morphs.fill(0);
  }

  /** 관절을 지금 자세에서 더 돌린다. */
  add(joint, x, y, z) {
    const w = this.weight;
    this.pose.add(joint, x * w, y * w, z * w);
  }

  /** 관절을 정해진 각도로 돌린다. */
  aim(joint, x, y, z) {
    this.pose.aim(joint, x, y, z, this.weight);
  }

  /** 관절의 자리를 옮긴다. */
  shift(joint, x, y, z) {
    const w = this.weight;
    this.pose.shift(joint, x * w, y * w, z * w);
  }

  lift(y) {
    this.pose.lift(y * this.weight);
  }

  squash(amount) {
    this.pose.squash(amount * this.weight);
  }

  /** 세부 얼굴 조절값(MORPH_NAMES)을 더한다. */
  morph(name, value) {
    const index = MORPH_INDEX.get(name);
    if (index !== undefined) this.morphs[index] += value * this.weight;
  }

  /** 어디를 볼지. x, y 는 -1~1, 화면 오른쪽 위가 (1, 1). */
  look(x, y) {
    this.lookX = x * this.weight;
    this.lookY = y * this.weight;
  }
}

/** 0~1 을 천천히 출발해서 천천히 멈추는 곡선으로 바꾼다. */
function smoothStep(v) {
  const t = Math.min(1, Math.max(0, v));
  return t * t * (3 - 2 * t);
}

/** Dart 가 넘겨 준 함수를 부른다. 거기서 난 오류가 그리기를 멈추면 안 된다. */
function notify(callback, ...values) {
  if (typeof callback !== 'function') return;
  try {
    callback(...values);
  } catch (error) {
    console.error('[mascot]', error);
  }
}

/** 최근 1초의 초당 프레임 수와 프레임당 계산 시간을 잰다. */
class FrameMeter {
  constructor() {
    this.fps = 0;
    this.cpuMs = 0;
    this._frames = 0;
    this._cpuSum = 0;
    this._windowStart = performance.now();
  }

  record(cpuMs, now) {
    this._frames += 1;
    this._cpuSum += cpuMs;
    const elapsed = now - this._windowStart;
    if (elapsed >= 1000) {
      this.fps = (this._frames * 1000) / elapsed;
      this.cpuMs = this._cpuSum / this._frames;
      this._frames = 0;
      this._cpuSum = 0;
      this._windowStart = now;
    }
  }
}

const clamp01 = (v) => Math.min(1, Math.max(0, v));
const clampUnit = (v) => Math.min(1, Math.max(-1, v));
/** 프레임 시간이 달라도 같은 빠르기로 목표에 다가가게 하는 비율. */
const approach = (speed, delta) => 1 - Math.exp(-speed * delta);

const MORPH_INDEX = new Map(MORPH_NAMES.map((name, index) => [name, index]));
const EXPRESSION_NAMES = Object.keys(EXPRESSIONS);
/** 표정마다 [조절값 번호, 비율] 목록으로 미리 풀어 둔다. */
const EXPRESSION_RECIPES = new Map(
  EXPRESSION_NAMES.map((name) => [
    name,
    Object.entries(EXPRESSIONS[name]).map(([morph, amount]) => [MORPH_INDEX.get(morph), amount]),
  ]),
);
const EYE_BLINK_LEFT = MORPH_INDEX.get('eyeBlinkLeft');
const EYE_BLINK_RIGHT = MORPH_INDEX.get('eyeBlinkRight');

class Mascot {
  constructor(container, options) {
    this.container = container;
    this.maxFps = options.maxFps ?? 60;
    this.pixelRatioCap = options.pixelRatioCap ?? 2;
    this.followPointer = options.followPointer ?? true;
    this.idle = options.idle ?? true;
    this.autoBlink = options.autoBlink ?? true;
    this.framing = options.framing ?? 'bust';

    this.scene = new THREE.Scene();
    this.camera = new THREE.PerspectiveCamera(24, 1, 0.05, 30);
    this.renderer = new THREE.WebGLRenderer({ antialias: true, alpha: true });
    this.renderer.setClearColor(0x000000, 0);
    this.renderer.setPixelRatio(
      Math.min(window.devicePixelRatio || 1, this.pixelRatioCap),
    );

    const canvas = this.renderer.domElement;
    canvas.style.width = '100%';
    canvas.style.height = '100%';
    canvas.style.display = 'block';
    // 터치와 클릭은 Flutter 가 받는다. 캔버스는 그림만 그린다.
    canvas.style.pointerEvents = 'none';
    container.appendChild(canvas);

    // 위에서 오는 부드러운 빛과, 왼쪽 위 앞에서 비추는 빛.
    this.scene.add(new THREE.HemisphereLight(0xffffff, 0xfff1e2, 1.55));
    this.scene.add(new THREE.AmbientLight(0xffffff, 0.7));
    const light = new THREE.DirectionalLight(0xfff6ea, 1.1);
    light.position.set(-0.5, 0.9, 1.3).normalize();
    this.scene.add(light);

    this.hamster = null;
    this.pose = new Pose();
    this.meter = new FrameMeter();
    this.gesture = null;
    // 하고 있는 운동. 없으면 null. playExercise 참고.
    this.exercise = null;
    this._exerciseMorphs = new Float32Array(MORPH_NAMES.length);
    this._body = new ExerciseBody(this.pose, this._exerciseMorphs);

    this.expressionNames = EXPRESSION_NAMES;
    this.morphNames = MORPH_NAMES;
    this._expressionTargets = new Map(EXPRESSION_NAMES.map((name) => [name, 0]));
    this._expressionValues = new Map(EXPRESSION_NAMES.map((name) => [name, 0]));
    this._morphTargets = new Map();
    this._morphValues = new Map();
    this._weights = new Float32Array(MORPH_NAMES.length);

    this._look = { x: 0, y: 0 };
    this._lookGoal = { x: 0, y: 0 };
    this._manualLook = false;
    this._pointerMovedAt = -Infinity;

    this._blink = 0;
    this._nextBlinkAt = 1.5;
    this._blinkStartedAt = -1;

    // 가만히 있을 때의 작은 움직임: 귀 까딱, 코 씰룩.
    this._ear = { side: 0, startedAt: -1, nextAt: 2.5, left: 0, right: 0 };
    this._sniff = { startedAt: -1, nextAt: 4, value: 0 };

    this._cameraGoal = { position: new THREE.Vector3(0, 0.6, 3), target: new THREE.Vector3(0, 0.6, 0) };
    this._cameraTarget = new THREE.Vector3(0, 0.6, 0);
    this._cameraSettled = false;

    this._visible = true;
    this._disposed = false;
    this._lastFrame = performance.now();
    this._clock = 0;
    this._loadMs = 0;

    this._onPointerMove = (event) => {
      if (this._manualLook) return;
      const rect = this.renderer.domElement.getBoundingClientRect();
      const centerX = rect.left + rect.width / 2;
      const centerY = rect.top + rect.height / 2;
      const reach = Math.max(window.innerWidth, window.innerHeight) / 2;
      this._lookGoal.x = clampUnit((event.clientX - centerX) / reach);
      this._lookGoal.y = clampUnit(-(event.clientY - centerY) / reach);
      this._pointerMovedAt = this._clock;
    };
    if (this.followPointer) {
      window.addEventListener('pointermove', this._onPointerMove, {
        passive: true,
        capture: true,
      });
    }

    this._resizeObserver = new ResizeObserver(() => this._resize());
    this._resizeObserver.observe(container);
    this._intersectionObserver = new IntersectionObserver((entries) => {
      this._visible = entries[entries.length - 1].isIntersecting;
    });
    this._intersectionObserver.observe(container);

    this._frame = this._frame.bind(this);
  }

  /** 햄스터를 만들어 장면에 넣고 그리기를 시작한다. */
  start() {
    const startedAt = performance.now();
    this.hamster = new Hamster();
    this.scene.add(this.hamster.object);

    this._update(0, 0);
    this._resize();
    this._frameCamera(true);
    this.renderer.render(this.scene, this.camera);

    this._loadMs = performance.now() - startedAt;
    this._lastFrame = performance.now();
    this._raf = requestAnimationFrame(this._frame);
  }

  /** 구도(face/bust/full)에 맞는 카메라 위치를 정한다. */
  _frameCamera(immediate) {
    if (!this.hamster) return;
    // 운동하는 동안에는 운동에 맞는 구도로 본다: 얼굴 운동은 얼굴을 크게,
    // 나머지는 팔다리가 잘리지 않게 넓게.
    const framing = this.exercise ? (this.exercise.spec.framing ?? 'wide') : this.framing;
    const frame = this.hamster.frames[framing] ?? this.hamster.frames.bust;
    const height = frame.top - frame.bottom;
    const halfFov = THREE.MathUtils.degToRad(this.camera.fov / 2);
    const distanceForHeight = height / 2 / Math.tan(halfFov);
    const distanceForWidth = frame.width / 2 / (Math.tan(halfFov) * this.camera.aspect);
    const distance = Math.max(distanceForHeight, distanceForWidth);
    // 세로로 긴 칸에서는 남는 공간이 생긴다. 전신은 발을 아래에 붙이고,
    // 얼굴과 상반신은 머리를 위에 붙여서 남는 만큼 몸을 더 보여 준다.
    // 몸 전체가 다 보이고도 남으면 남는 공간을 위아래로 똑같이 나눈다.
    const visibleHeight = 2 * distance * Math.tan(halfFov);
    const whole = this.hamster.frames.full;
    let centerY;
    if (framing === 'full' || framing === 'wide') {
      centerY = frame.bottom + visibleHeight / 2;
      centerY -= Math.max(0, frame.bottom + visibleHeight - whole.top) / 2;
    } else {
      centerY = frame.top - visibleHeight / 2;
      centerY += Math.max(0, whole.bottom - (frame.top - visibleHeight)) / 2;
    }
    this._cameraGoal.target.set(0, centerY, 0);
    this._cameraGoal.position.set(0, centerY, distance);
    if (immediate || !this._cameraSettled) {
      this.camera.position.copy(this._cameraGoal.position);
      this._cameraTarget.copy(this._cameraGoal.target);
      this.camera.lookAt(this._cameraTarget);
      this._cameraSettled = true;
    }
  }

  _resize() {
    const width = Math.max(1, this.container.clientWidth);
    const height = Math.max(1, this.container.clientHeight);
    this.renderer.setSize(width, height, false);
    this.camera.aspect = width / height;
    this.camera.updateProjectionMatrix();
    this._frameCamera(false);
  }

  _frame(now) {
    if (this._disposed) return;
    this._raf = requestAnimationFrame(this._frame);
    if (!this._visible) {
      this._lastFrame = now;
      return;
    }
    const interval = 1000 / this.maxFps;
    if (now - this._lastFrame < interval - 1.5) return;
    const delta = Math.min((now - this._lastFrame) / 1000, 0.1);
    this._lastFrame = now;

    const startedAt = performance.now();
    this._clock += delta;
    this._update(delta, this._clock);
    this.renderer.render(this.scene, this.camera);
    this.meter.record(performance.now() - startedAt, now);
  }

  _update(delta, time) {
    if (!this.hamster) return;
    this._updateLook(delta, time);
    this._updateBlink(time);
    this._updateIdle(time);
    this._updatePose(delta, time);
    this._updateFace(delta);
    this._updateCamera(delta);
  }

  _updateLook(delta, time) {
    if (!this._manualLook && time - this._pointerMovedAt > LOOK_IDLE_SECONDS) {
      this._lookGoal.x = 0;
      this._lookGoal.y = 0;
    }
    // 운동하는 동안에는 포인터를 따라가지 않고 운동이 정한 곳을 본다.
    const goalX = this.exercise ? this._body.lookX : this._lookGoal.x;
    const goalY = this.exercise ? this._body.lookY : this._lookGoal.y;
    const k = approach(LOOK_SPEED, delta);
    this._look.x += (goalX - this._look.x) * k;
    this._look.y += (goalY - this._look.y) * k;
  }

  _updateBlink(time) {
    if (!this.autoBlink) {
      this._blink = 0;
      return;
    }
    if (this._blinkStartedAt < 0 && time >= this._nextBlinkAt) {
      this._blinkStartedAt = time;
    }
    if (this._blinkStartedAt >= 0) {
      const p = (time - this._blinkStartedAt) / 0.17;
      if (p >= 1) {
        this._blink = 0;
        this._blinkStartedAt = -1;
        // 가끔 두 번 연달아 깜빡인다.
        this._nextBlinkAt = time + (Math.random() < 0.15 ? 0.25 : 2 + Math.random() * 4);
      } else {
        this._blink = p < 0.5 ? p * 2 : (1 - p) * 2;
      }
    }
  }

  /** 귀 까딱임과 코 씰룩임의 이번 프레임 값을 정한다. */
  _updateIdle(time) {
    const ear = this._ear;
    const sniff = this._sniff;
    ear.left = 0;
    ear.right = 0;
    sniff.value = 0;
    if (!this.idle) return;

    if (ear.startedAt < 0 && time >= ear.nextAt) {
      ear.startedAt = time;
      ear.side = Math.random() < 0.5 ? -1 : 1;
    }
    if (ear.startedAt >= 0) {
      const p = (time - ear.startedAt) / 0.32;
      if (p >= 1) {
        ear.startedAt = -1;
        ear.nextAt = time + 2.5 + Math.random() * 5;
      } else {
        const flick = Math.sin(p * Math.PI) * 0.9;
        if (ear.side < 0) ear.right = flick;
        else ear.left = flick;
      }
    }

    if (sniff.startedAt < 0 && time >= sniff.nextAt) sniff.startedAt = time;
    if (sniff.startedAt >= 0) {
      const p = (time - sniff.startedAt) / 0.9;
      if (p >= 1) {
        sniff.startedAt = -1;
        sniff.nextAt = time + 3 + Math.random() * 5;
      } else {
        sniff.value = Math.max(0, Math.sin(p * Math.PI * 6)) * envelope(p, 0.2);
      }
    }
  }

  _updatePose(delta, time) {
    const pose = this.pose;
    const hamster = this.hamster;
    pose.reset();

    if (this.idle) {
      // 숨쉬기, 몸의 느린 흔들림, 고개의 작은 움직임.
      const breath = Math.sin(time * 1.9);
      hamster.setBreath(breath);
      pose.add('leftUpperArm', 0, 0, -breath * 0.02);
      pose.add('rightUpperArm', 0, 0, breath * 0.02);
      pose.add('hips', 0, Math.sin(time * 0.45) * 0.035, 0);
      pose.add('spine', 0, 0, Math.sin(time * 0.62 + 1.3) * 0.014);
      pose.add(
        'head',
        Math.sin(time * 0.83 + 0.4) * 0.018,
        Math.sin(time * 0.57 + 2.1) * 0.03,
        Math.sin(time * 0.71) * 0.022,
      );
    } else {
      hamster.setBreath(0);
    }

    // 고개가 시선을 따라간다. 눈도 얼굴 위에서 조금 움직인다(hamster.applyFace).
    pose.add('neck', -this._look.y * 0.06, this._look.x * 0.1, 0);
    pose.add('head', -this._look.y * 0.15, this._look.x * 0.24, -this._look.x * 0.04);

    if (this.gesture) {
      this.gesture.elapsed += delta;
      const progress = this.gesture.elapsed / this.gesture.spec.seconds;
      if (progress >= 1) {
        this.gesture = null;
      } else {
        this.gesture.spec.apply(progress, pose);
      }
    }

    if (this.exercise) this._updateExercise(delta);

    const joints = hamster.joints;
    // 지난 프레임에 움직인 관절 중 이번에 값이 없는 관절은 원래대로 돌린다.
    if (this._posedJoints) {
      for (const name of this._posedJoints) {
        if (!pose.rotations.has(name) && joints[name]) joints[name].rotation.set(0, 0, 0);
      }
    }
    for (const [name, r] of pose.rotations) {
      if (joints[name]) joints[name].rotation.set(r[0], r[1], r[2]);
    }
    this._posedJoints = [...pose.rotations.keys()];

    // 자리를 옮긴 관절도 같다. 이번에 값이 없으면 원래 자리로 돌린다.
    if (this._shiftedJoints) {
      for (const name of this._shiftedJoints) {
        if (!pose.shifts.has(name)) hamster.setShift(name, 0, 0, 0);
      }
    }
    for (const [name, s] of pose.shifts) hamster.setShift(name, s[0], s[1], s[2]);
    this._shiftedJoints = [...pose.shifts.keys()];

    hamster.setBounce(pose.liftY, pose.squashAmount);
    hamster.setEars(this._ear.left, this._ear.right);
  }

  /**
   * 하고 있는 운동을 delta 초만큼 진행하고, 이번 프레임의 자세에 더한다.
   *
   * 순서: 준비 자세로 들어가기 → reps 번 되풀이 → 서 있는 자세로 돌아오기.
   * 한 번을 시작할 때마다 onCount(몇 번째) 를, 다 끝나면 onDone() 을 부른다.
   * stopExercise 로 멈춘 운동은 그 자리에서 서 있는 자세로 돌아오고 아무것도
   * 부르지 않는다.
   */
  _updateExercise(delta) {
    const run = this.exercise;
    const spec = run.spec;
    const lead = EXERCISE_LEAD_SECONDS;
    const body = this._body;

    if (run.stopping) {
      run.fade += delta;
      if (run.fade >= lead) {
        this._endExercise();
        return;
      }
      body.begin(run.weight * smoothStep(1 - run.fade / lead));
      spec.apply(run.p, run.rep, body);
      return;
    }

    run.elapsed += delta;
    const t = run.elapsed - lead;
    const main = spec.reps * spec.seconds;
    if (t < 0) {
      run.weight = smoothStep(run.elapsed / lead);
    } else if (t < main) {
      run.weight = 1;
      run.rep = Math.min(spec.reps - 1, Math.floor(t / spec.seconds));
      run.p = t / spec.seconds - run.rep;
      if (run.rep + 1 > run.counted) {
        run.counted = run.rep + 1;
        notify(run.onCount, run.counted);
        // onCount 안에서 운동을 멈추거나 바꿨을 수 있다.
        if (this.exercise !== run || run.stopping) return;
      }
    } else if (t < main + lead) {
      run.weight = smoothStep(1 - (t - main) / lead);
      run.rep = spec.reps - 1;
      run.p = 1;
    } else {
      this._endExercise();
      notify(run.onDone);
      return;
    }
    body.begin(run.weight);
    spec.apply(run.p, run.rep, body);
  }

  _endExercise() {
    this.exercise = null;
    this._body.begin(0);
    // 운동하는 동안 바꿔 둔 구도를 원래대로.
    this._frameCamera(false);
  }

  /** 표정과 세부 조절값을 부드럽게 목표로 옮기고, 합쳐서 햄스터 얼굴에 쓴다. */
  _updateFace(delta) {
    const k = approach(FACE_SPEED, delta);
    const weights = this._weights;
    weights.fill(0);

    for (const name of EXPRESSION_NAMES) {
      const target = this._expressionTargets.get(name);
      let value = this._expressionValues.get(name);
      if (value === target && value === 0) continue;
      value += (target - value) * k;
      if (Math.abs(target - value) < 0.001) value = target;
      this._expressionValues.set(name, value);
      for (const [index, amount] of EXPRESSION_RECIPES.get(name)) {
        weights[index] += value * amount;
      }
    }

    for (const [name, target] of this._morphTargets) {
      let value = this._morphValues.get(name) ?? 0;
      value += (target - value) * k;
      if (Math.abs(target - value) < 0.001) value = target;
      if (value === 0 && target === 0) {
        this._morphTargets.delete(name);
        this._morphValues.delete(name);
        continue;
      }
      this._morphValues.set(name, value);
      weights[MORPH_INDEX.get(name)] += value;
    }

    // 운동이 정한 얼굴. 운동의 곡선이 이미 부드러워서 그대로 더한다.
    if (this.exercise) {
      const extra = this._exerciseMorphs;
      for (let i = 0; i < weights.length; i += 1) weights[i] += extra[i];
    }

    weights[EYE_BLINK_LEFT] = Math.max(weights[EYE_BLINK_LEFT], this._blink);
    weights[EYE_BLINK_RIGHT] = Math.max(weights[EYE_BLINK_RIGHT], this._blink);
    for (let i = 0; i < weights.length; i += 1) weights[i] = clamp01(weights[i]);

    this.hamster.applyFace(weights, this._look.x, this._look.y, this._sniff.value);
  }

  _updateCamera(delta) {
    const k = approach(CAMERA_SPEED, delta);
    this.camera.position.lerp(this._cameraGoal.position, k);
    this._cameraTarget.lerp(this._cameraGoal.target, k);
    this.camera.lookAt(this._cameraTarget);
  }

  // ---- 바깥에서 부르는 함수 ----

  setExpression(name, value) {
    if (!this._expressionTargets.has(name)) return;
    this._expressionTargets.set(name, clamp01(value));
  }

  setMorph(name, value) {
    if (!MORPH_INDEX.has(name)) return;
    this._morphTargets.set(name, clamp01(value));
    if (!this._morphValues.has(name)) this._morphValues.set(name, 0);
  }

  resetFace() {
    for (const name of this._expressionTargets.keys()) {
      this._expressionTargets.set(name, 0);
    }
    for (const name of this._morphTargets.keys()) {
      this._morphTargets.set(name, 0);
    }
  }

  /** 시선을 직접 정한다. x, y 는 -1~1. 화면 오른쪽 위가 (1, 1). */
  setLook(x, y) {
    this._manualLook = true;
    this._lookGoal.x = clampUnit(x);
    this._lookGoal.y = clampUnit(y);
  }

  /** 시선을 다시 포인터에 맡긴다. */
  releaseLook() {
    this._manualLook = false;
    this._pointerMovedAt = -Infinity;
  }

  /**
   * 몸짓을 한 번 한다. 운동하는 동안에는 하지 않는다. 멈춘 운동이 서 있는
   * 자세로 돌아오는 동안에는 해도 된다.
   */
  playGesture(name) {
    const spec = GESTURES[name];
    if (!spec || (this.exercise && !this.exercise.stopping)) return false;
    this.gesture = { spec, elapsed: 0 };
    return true;
  }

  /**
   * 따라 하기 운동을 처음부터 보여 준다. 하던 운동이나 몸짓은 그만둔다.
   *
   * onCount(n): n 번째를 시작할 때 (1 부터). onDone(): 마지막까지 다 하고
   * 서 있는 자세로 돌아왔을 때. 도중에 stopExercise 나 다른 playExercise 가
   * 불리면 그 뒤로는 둘 다 부르지 않는다.
   */
  playExercise(name, onCount, onDone) {
    const spec = EXERCISES[name];
    if (!spec) return false;
    this.gesture = null;
    this.exercise = {
      name,
      spec,
      elapsed: 0,
      counted: 0,
      rep: 0,
      p: 0,
      weight: 0,
      stopping: false,
      fade: 0,
      onCount,
      onDone,
    };
    this._body.begin(0);
    this._frameCamera(false);
    return true;
  }

  /** 하던 운동을 멈추고 서 있는 자세로 돌아온다. */
  stopExercise() {
    const run = this.exercise;
    if (!run || run.stopping) return;
    run.stopping = true;
    run.fade = 0;
  }

  setFraming(framing) {
    this.framing = framing;
    this._frameCamera(false);
  }

  setMaxFps(fps) {
    this.maxFps = Math.max(1, fps);
  }

  setIdle(enabled) {
    this.idle = enabled;
  }

  setAutoBlink(enabled) {
    this.autoBlink = enabled;
  }

  getStats() {
    const info = this.renderer.info;
    const memory = performance.memory;
    const size = this.renderer.getDrawingBufferSize(new THREE.Vector2());
    return {
      fps: this.meter.fps,
      cpuMs: this.meter.cpuMs,
      triangles: info.render.triangles,
      drawCalls: info.render.calls,
      textures: info.memory.textures,
      geometries: info.memory.geometries,
      jsHeapMb: memory ? memory.usedJSHeapSize / 1048576 : -1,
      loadMs: this._loadMs,
      bufferWidth: size.x,
      bufferHeight: size.y,
      maxFps: this.maxFps,
    };
  }

  dispose() {
    if (this._disposed) return;
    this._disposed = true;
    cancelAnimationFrame(this._raf);
    window.removeEventListener('pointermove', this._onPointerMove, { capture: true });
    this._resizeObserver.disconnect();
    this._intersectionObserver.disconnect();
    if (this.hamster) {
      this.scene.remove(this.hamster.object);
      this.hamster.dispose();
      this.hamster = null;
    }
    this.renderer.dispose();
    this.renderer.forceContextLoss();
    this.renderer.domElement.remove();
  }
}

/**
 * [container] 안에 햄스터를 띄운다.
 *
 * options: framing('face' | 'bust' | 'full'), maxFps, pixelRatioCap,
 * followPointer, idle, autoBlink.
 *
 * 돌려주는 객체는 Dart 에서 그대로 부를 수 있게 함수만 담는다.
 */
export async function mountMascot(container, options) {
  const mascot = new Mascot(container, options ?? {});
  try {
    mascot.start();
  } catch (error) {
    mascot.dispose();
    throw error;
  }
  return {
    expressionNames: () => [...mascot.expressionNames],
    morphNames: () => [...mascot.morphNames],
    gestureNames: () => Object.keys(GESTURES),
    exerciseNames: () => Object.keys(EXERCISES),
    setExpression: (name, value) => mascot.setExpression(name, value),
    setMorph: (name, value) => mascot.setMorph(name, value),
    resetFace: () => mascot.resetFace(),
    setLook: (x, y) => mascot.setLook(x, y),
    releaseLook: () => mascot.releaseLook(),
    playGesture: (name) => mascot.playGesture(name),
    playExercise: (name, onCount, onDone) => mascot.playExercise(name, onCount, onDone),
    stopExercise: () => mascot.stopExercise(),
    setFraming: (framing) => mascot.setFraming(framing),
    setMaxFps: (fps) => mascot.setMaxFps(fps),
    setIdle: (enabled) => mascot.setIdle(enabled),
    setAutoBlink: (enabled) => mascot.setAutoBlink(enabled),
    getStats: () => mascot.getStats(),
    dispose: () => mascot.dispose(),
  };
}
