# 마스코트 (web/mascot)

앱의 마스코트 햄스터를 브라우저에서 그리는 부분이다. Flutter 패키지가 아니라
오픈소스 JavaScript 라이브러리 Three.js 를 그대로 가져와서 쓴다.

햄스터는 모델 파일(.glb, .vrm 같은 것)이 없다. 몸과 얼굴을 전부 코드로 만든다.

| 폴더 / 파일 | 내용 |
|---|---|
| `mascot.js` | 우리가 쓴 코드. 햄스터를 화면에 그리고 표정, 시선, 몸짓을 움직인다. |
| `hamster.js` | 우리가 쓴 코드. 햄스터의 생김새와 얼굴 조절값. |
| `vendor/three/` | [Three.js](https://github.com/mrdoob/three.js) 0.187.0 (MIT). 3D 그리기. |

`vendor/` 안의 파일은 npm 패키지에서 복사한 그대로이고 고치지 않았다.
`vendor/three/LICENSE` 파일은 지우면 안 된다.

## 어떻게 불러오나

`web/index.html` 의 `importmap` 이 `three` 라는 이름을 `vendor/` 안의 파일로
연결한다. Flutter 쪽
(`lib/features/mascot/presentation/services/mascot_engine_web.dart`)이 캐릭터를
처음 보여줄 때 `mascot.js` 를 불러오므로, 캐릭터가 없는 화면에서는 이 파일들을
내려받지 않는다.

## 모바일 앱에서는

iOS / Android 앱에는 브라우저가 없어서, 앱 안에 작은 웹 화면(WebView)을 띄우고
거기에 같은 햄스터를 그린다. 햄스터 코드는 웹과 똑같은 이 폴더의 파일이다.

| 파일 | 내용 |
|---|---|
| `assets/mascot/index.html` | WebView 가 여는 페이지. 앱과 햄스터 사이에서 말을 전한다. |
| `assets/mascot/mascot.bundle.js` | 이 폴더의 파일들을 하나로 묶은 것. **직접 고치지 않는다.** |
| `assets/mascot/THREE_LICENSE.txt` | 묶음 안에 든 Three.js 의 라이선스. 지우면 안 된다. |
| `tool/build_mascot_bundle.mjs` | 묶음 파일을 만드는 스크립트. |

웹은 `mascot.js`, `hamster.js`, Three.js 를 따로따로 불러오지만, 앱 안의 WebView 는
그렇게 불러오지 못한다. 그래서 오픈소스 묶음 도구
[esbuild](https://github.com/evanw/esbuild) (MIT)로 한 파일로 만들어 둔다.

**이 폴더의 `.js` 파일을 고쳤으면 묶음을 다시 만들어야 한다.** 프로젝트 폴더에서:

```
node tool/build_mascot_bundle.mjs
```

안 만들면 모바일 앱의 햄스터만 옛날 모습으로 남는다. 잊어버려도
`test/mascot_bundle_test.dart` 가 실패해서 알려 준다.

Flutter 쪽은 `lib/features/mascot/presentation/services/mascot_engine_webview.dart`
이다. 앱은 페이지의 `mascotBridge` 함수를 부르고, 페이지는 `MascotBridge` 통로로
앱에 소식(준비됨, 동작 횟수 등)을 보낸다.

웹과 다른 점:

- 눈이 포인터를 따라가지 않는다 (앱에서는 터치가 햄스터 페이지까지 가지 않는다).
- "그만 보기"와 "햄스터 한마디" 설정이 앱을 껐다 켜면 처음으로 돌아간다.
- 데스크톱 앱(macOS, Windows, Linux)에서는 햄스터가 나오지 않는다.

## 바깥에서 쓰는 방법

`mascot.js` 의 `mountMascot(container, options)` 하나만 쓴다. 돌려주는 객체의 함수:

| 함수 | 하는 일 |
|---|---|
| `setExpression(이름, 0~1)` | 표정 13개 중 하나를 켠다 (`happy`, `aa`, `blink` …). |
| `setMorph(이름, 0~1)` | 세부 얼굴 조절값 하나를 움직인다 (`cheekPuffLeft` …). |
| `resetFace()` | 표정과 조절값을 모두 0 으로. |
| `setLook(x, y)` / `releaseLook()` | 시선을 정한다 / 다시 포인터를 따라가게 한다. |
| `playGesture(이름)` | 몸짓 한 번 (`nod`, `shake`, `wave`, `cheer`). |
| `setFraming(이름)` | 보이는 범위 (`face`, `bust`, `full`). |
| `setMaxFps(숫자)` | 1초에 최대 몇 번 그릴지. |
| `getStats()` | 지금 얼마나 무거운지. |
| `dispose()` | 정리. |

이 이름들은 Flutter 쪽 enum(`MascotExpression`, `MascotGesture`,
`MascotFraming`)의 `key` 와 같아야 한다. `test/mascot_domain_test.dart` 가 확인한다.

## 얼굴이 움직이는 방식

`hamster.js` 의 얼굴은 세 겹이다.

1. **피부**: 머리 모양의 메시. 볼을 부풀리거나 턱을 내리면 꼭짓점이 움직인다.
2. **이목구비**: 눈, 눈썹, 코, 입. 피부 위에 얇게 얹은 작은 메시이고,
   조절값이 바뀔 때마다 모양을 다시 계산한다.
3. **변형**: 피부와 이목구비에 똑같이 적용하는 "밀고 당기기" 계산.
   그래서 얼굴이 찌그러져도 이목구비가 피부에 붙어 있다.

세부 조절값은 36개다 (`MORPH_NAMES`). 이름은 ARKit 얼굴 인식이 쓰는 이름을
따랐다 (`jawOpen`, `cheekPuff`, `mouthSmileLeft` …). MediaPipe 얼굴 인식도 거의
같은 이름으로 값을 내놓으므로, 나중에 카메라로 읽은 표정을 그대로 넣을 수 있다.
`cheekPuffLeft`, `cheekPuffRight`, `earDown*`, `faceSquash`, `faceStretch` 는
햄스터에만 있는 이름이다. Left / Right 는 햄스터 자신의 왼쪽 / 오른쪽이다.

표정 13개(`EXPRESSIONS`)는 이 조절값들의 조합이다. 예를 들어 `happy` 는
입꼬리 올리기 + 볼 올리기 + 웃는 눈 + 입 조금 벌리기다.

## 무게

그리는 비용은 화면 크기보다 "1초에 몇 번 그리나"에 달려 있다. 화면 구석에
작게 둘 때는 `setMaxFps(30)` 이하로 쓴다. 화면 밖으로 나가면 그리기를 멈춘다.

## Three.js 버전을 올릴 때

```
npm install three
```

을 아무 빈 폴더에서 실행한 뒤 아래 파일을 같은 위치로 복사한다.

- `node_modules/three/build/three.module.js`, `three.core.js` → `vendor/three/build/`
- `node_modules/three/LICENSE` → `vendor/three/LICENSE`

그다음 `node tool/build_mascot_bundle.mjs` 로 모바일 앱용 묶음도 다시 만든다.
