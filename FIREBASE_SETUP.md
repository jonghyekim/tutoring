# Firebase 로그인 설정 순서

이 프로젝트에는 **Firebase 로그인(이메일/비밀번호 + Google)** 이 `firebase_ui_auth`
패키지로 구현되어 있습니다. 로그인 화면, 회원가입 화면, 비밀번호 재설정 화면,
프로필(로그아웃) 화면은 모두 패키지가 그려 주고, 우리는 홈 화면과 연결만 했습니다.

코드는 끝났지만 **Firebase 프로젝트 연결은 본인 Google 계정으로 직접 해야 합니다.**
아래 순서대로 한 번만 하면 됩니다. 15~20분 정도 걸립니다.

참고한 공식 자료
- Firebase 코드랩: https://firebase.google.com/codelabs/firebase-auth-in-flutter-apps
- firebase_ui_auth 패키지: https://pub.dev/packages/firebase_ui_auth

---

## 어떤 파일이 바뀌었나

| 파일 | 역할 |
|---|---|
| `lib/main.dart` | Firebase 초기화, 로그인 방법 등록, 화면 이동 규칙(go_router) |
| `lib/home_screen.dart` | 홈 화면. 로그인 상태에 따라 다른 내용을 보여줌 |
| `lib/firebase_options.dart` | **임시 파일.** 2단계의 `flutterfire configure` 가 실제 내용으로 교체 |
| `pubspec.yaml` | Firebase 패키지 추가. **Flutter 3.29.3 과 맞는 버전으로 고정**해 두었으니 `flutter pub upgrade` 로 올리지 마세요 (주석에 이유 적어 둠). SocialIcons 폰트 등록 |
| `ios/Podfile`, `ios/Runner.xcodeproj` | iOS 최소 버전 15.0 (Firebase SDK 와 Xcode 27 요구사항). Podfile 이 모든 Pod 의 최소 버전도 15.0 으로 맞춤 |
| `macos/Podfile`, `macos/Runner.xcodeproj`, `macos/Runner/*.entitlements` | macOS 최소 버전 12.0, 인터넷 접속 권한 |
| `android/app/build.gradle.kts` | Android 최소 버전 23 (Firebase Auth 요구사항) |
| `lib/setup_required_screen.dart` | Firebase 설정이 없을 때 보여주는 안내 화면 |
| `test/` | 카운터 테스트는 삭제(Firebase 없이는 실행 불가), 안내 화면 테스트 추가 |

---

## 0. 준비: `flutterfire` 명령 경로 추가 (한 번만)

Firebase CLI(`firebase`)와 FlutterFire CLI(`flutterfire`)는 이미 설치되어 있습니다.
다만 `flutterfire` 가 설치된 폴더가 터미널 PATH 에 없어서 한 줄 추가해야 합니다.

```bash
echo 'export PATH="$PATH:$HOME/.pub-cache/bin"' >> ~/.zshrc
source ~/.zshrc
```

확인:

```bash
firebase --version      # 15.x 가 나오면 성공
flutterfire --version   # 1.4.1 이 나오면 성공
```

---

## 1. Firebase CLI 로그인

```bash
firebase login
```

브라우저가 열리면 Google 계정으로 로그인하고 **허용**을 누릅니다.
터미널에 `Success! Logged in as ...` 가 나오면 됩니다.

---

## 2. Firebase 프로젝트 만들기 + 앱 연결

프로젝트 폴더에서 실행합니다.

```bash
cd /Users/rebecakim/Documents/moapp/tutoring
flutterfire configure
```

질문이 차례로 나옵니다. 방향키로 움직이고, 스페이스로 체크, 엔터로 확정합니다.

1. **Select a Firebase project** → 이미 만든 프로젝트가 있으면 선택.
   없으면 `<create a new project>` 를 고르고 이름을 입력합니다. 예: `moapp-tutoring`
2. **Which platforms should your configuration support?** → `android`, `ios`, `macos`, `web`
   네 개 모두 체크하고 엔터.
3. Android / iOS / macOS 번들 ID 질문 → 기본값 `com.example.tutoring` 그대로 엔터.
4. `google-services` 플러그인을 Gradle 파일에 적용할지 묻는 y/n 질문 → `y`.

끝나면 아래 파일이 생기거나 바뀝니다. **모두 그대로 두고 커밋해도 됩니다.**

- `lib/firebase_options.dart` (임시 파일이 실제 설정으로 교체됨)
- `firebase.json`
- `ios/Runner/GoogleService-Info.plist`
- `macos/Runner/GoogleService-Info.plist`
- `android/app/google-services.json`

---

## 3. 콘솔에서 로그인 방법 켜기

1. https://console.firebase.google.com 접속 → 방금 만든 프로젝트 클릭
2. 왼쪽 메뉴 **빌드 > Authentication** → **시작하기**
3. **Sign-in method** 탭에서
   - **이메일/비밀번호** → 사용 설정 켜기 → 저장
   - **Google** → 사용 설정 켜기 → 프로젝트 지원 이메일 선택 → 저장

이 단계를 빼먹으면 로그인할 때 `operation-not-allowed` 에러가 납니다.

**Google 을 켠 뒤에는 `flutterfire configure` 를 한 번 더 실행하세요.** Google 로그인용 ID 는
콘솔에서 Google 을 켜는 순간 만들어지기 때문에, 그 전에 받은 설정 파일에는 들어 있지 않습니다.

```bash
cd /Users/rebecakim/Documents/moapp/tutoring
flutterfire configure --project=moapp-tutoring --platforms=android,ios,macos,web --yes --overwrite-firebase-options
```

이 명령은 질문 없이 끝까지 돌아가며, 기존 파일을 최신 값으로 덮어씁니다.

---

## 4. 웹 클라이언트 ID 붙이기 (Chrome 에서 Google 로그인용)

1. 3단계의 Sign-in method 탭에서 **Google** 을 다시 클릭
2. 아래쪽 **웹 SDK 구성** 을 펼치고 **웹 클라이언트 ID** 를 복사합니다.
   `…apps.googleusercontent.com` 으로 끝나는 긴 문자열입니다.
3. `lib/main.dart` 를 열어 아래 부분을 복사한 값으로 바꿉니다.

```dart
const String googleWebClientId =
    'YOUR_WEB_CLIENT_ID.apps.googleusercontent.com';
```

iPhone 과 Android 는 2단계에서 생긴 설정 파일을 쓰므로 이 값이 없어도 Google 로그인이 됩니다.

---

## 5. iPhone 시뮬레이터에서 Google 로그인하려면: URL 스킴 추가

이메일 로그인만 쓸 거면 건너뛰어도 됩니다.

1. `ios/Runner/GoogleService-Info.plist` 를 열어 `REVERSED_CLIENT_ID` 의 값을 복사합니다.
   이 항목이 없다면 3단계의 "한 번 더 실행" 을 아직 안 한 것입니다.
   `com.googleusercontent.apps.…` 로 시작합니다.
2. `ios/Runner/Info.plist` 를 열어 맨 아래 `</dict>` **바로 위**에 붙입니다.

```xml
	<key>CFBundleURLTypes</key>
	<array>
		<dict>
			<key>CFBundleTypeRole</key>
			<string>Editor</string>
			<key>CFBundleURLSchemes</key>
			<array>
				<string>여기에 REVERSED_CLIENT_ID 값을 붙이세요</string>
			</array>
		</dict>
	</array>
```

---

## 6. 실행

```bash
fvm flutter run -d chrome     # Chrome 에서 실행
fvm flutter run               # iPhone 시뮬레이터 (먼저 open -a Simulator)
```

홈 화면의 **로그인 / 회원가입** 버튼을 누르면 Firebase UI 로그인 화면이 나옵니다.
처음이면 이메일을 입력하고 **Register** 를 눌러 가입하세요.

---

## 플랫폼별 지원 현황

| 실행 환경 | 이메일 로그인 | Google 로그인 |
|---|---|---|
| Chrome (웹) | 됨 | 됨 (4단계 필요) |
| iPhone 시뮬레이터 | 됨 (아래 주의) | 됨 (5단계 필요, 아래 주의) |
| macOS 데스크톱 앱 | 됨 (아래 참고) | 안 됨. macOS 전용 클라이언트 ID 와 URL 스킴을 따로 넣어야 해서 지금은 미지원 |
| Android | 됨 | 됨. 단, Firebase 콘솔에 SHA-1 등록 필요. 이 Mac 에는 Android SDK 가 없어 아직 빌드 불가 |

Google 로그인을 테스트할 때는 **Chrome 또는 iPhone 시뮬레이터**를 쓰세요.

**iPhone 시뮬레이터 주의:** 이 Mac 의 Xcode 27 에는 iOS 27 시뮬레이터만 설치되어 있는데,
Flutter 3.29.3 으로 만든 앱은 iOS 27 에서 실행이 거부됩니다 (Firebase 와 무관한 Flutter 버전 문제).
빌드는 되지만 켜자마자 꺼지고, 로그에 `UIScene life cycle is required` 가 찍힙니다.
해결 방법은 HOW_TO_RUN.md 의 "If something goes wrong" 항목을 보세요.

macOS 앱에서 로그인 상태를 저장하려면 Xcode 에서 **Keychain Sharing** 기능을 켜고 Apple ID
팀으로 서명해야 합니다 (Runner 선택 → Signing & Capabilities → + Capability → Keychain Sharing).
Apple 개발자 계정 없이는 빌드가 막히기 때문에 기본 설정에서는 빼 두었습니다.

### 패키지 버전을 올리면 안 되는 이유

`pubspec.yaml` 의 Firebase 패키지들은 Flutter 3.29.3 에서 컴파일되는 마지막 버전으로 고정되어 있습니다.
최신 버전(`firebase_auth` 6.3 이상, `firebase_ui_auth` 3.0.1 이상 등)은 pub.dev 에서는 설치가 되지만
빌드할 때 아래와 같은 에러가 납니다.

- 웹: `Error: Type 'Brightness' not found` (firebase_ui_shared 1.4.2 / firebase_ui_oauth 2.0.1)
- iOS: `Cannot find type 'FlutterSceneLifeCycleDelegate' in scope` (firebase_auth 6.3.0 이상)

이 에러가 보이면 누군가 버전을 올린 것이니 `git diff pubspec.yaml` 로 확인하고 되돌리세요.

---

## 문제 해결

**앱을 켰는데 "Firebase 설정이 필요합니다" 화면이 나옴**
2단계(`flutterfire configure`)를 아직 안 했거나 실패했습니다. 화면 아래 "에러 내용"에 원인이 적혀 있습니다.

**`[firebase_auth/operation-not-allowed]`**
3단계에서 해당 로그인 방법을 켜지 않았습니다.

**Chrome 에서 Google 팝업이 바로 닫히거나 `unauthorized-domain` 에러**
콘솔 Authentication > Settings > 승인된 도메인에 `localhost` 가 있는지 확인하세요. 기본으로 들어 있습니다.

**iPhone 에서 Google 버튼을 눌러도 반응이 없거나 앱이 꺼짐**
5단계 URL 스킴이 빠졌거나 값이 틀렸습니다.

**`pod install` 관련 에러**, 특히 `CocoaPods's specs repository is too out-of-date to satisfy dependencies`
패키지 버전이 바뀐 뒤 예전 `Podfile.lock` 이 남아 있으면 이 에러가 납니다. lock 파일과 Pods 폴더를 지우고 다시 실행하세요.

```bash
rm -rf ios/Pods ios/Podfile.lock macos/Pods macos/Podfile.lock
fvm flutter clean
fvm flutter pub get
fvm flutter run
```

그래도 같은 에러면 `pod repo update` 를 한 번 실행한 뒤 다시 시도하세요.

**`command not found: flutterfire`**
0단계를 안 했거나, 0단계 이후 새 터미널을 열지 않았습니다.


fvm flutter run -d chrome