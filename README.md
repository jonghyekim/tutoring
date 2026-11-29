# StudyTogether

A maintainable Flutter + Firebase learning app based on the StudyTogether Figma
design. The current implementation covers onboarding, authentication,
Tutor/Tutee role selection, the responsive mobile/web home, real Firestore class
creation/joining, and the student class-home experience.
The published-note flow is also connected end to end: class notes, a block-based
reader, and private memo/highlight/bookmark annotations.
Tutors can now create and edit the same notes, arrange document blocks, author a
multiple-choice Quick Check, save drafts, publish/unpublish, and delete notes.
Tutor Quiz management is also Firestore-backed: tutors can create multi-question
multiple-choice quizzes, reorder questions, save drafts, publish/unpublish, edit,
and delete them. Note quiz blocks can link to any question in a published quiz.
Tutees can solve published quizzes with immediate feedback, store independent
attempts for every run, and answer the same questions inline from Note Quick
Check blocks. Wrong answers feed a personal review list (오답 노트) with detail
and retry screens, and every signed-in screen follows one responsive frame for
mobile, tablet and desktop.
A calendar (month grid by the open-source `table_calendar` package) shows Korean
public holidays from the open-source Nager.Date API, quiz deadlines, and class
events scheduled by the tutor.

## Stack

- Flutter 3.29.3 / Dart 3.7.2
- Firebase Authentication and Cloud Firestore
- Riverpod
- go_router
- Feature-first, lightly layered architecture

## Run

```bash
flutter pub get
flutter run -d chrome
```

Firestore rules tests run against the emulator (needs Node and Java):

```bash
cd firestore_rules_test
npm install
npm run test:emulator
```

Firebase Authentication and the Seoul-region Firestore database are connected to
`tugether-a3dea`. Class creation and invite-code joining use the signed-in user's
real Firestore data; no preview classes are inserted automatically. Email/password
and Google sign-in are enabled for web registration and login.

See [ARCHITECTURE.md](ARCHITECTURE.md) for boundaries and the recommended next
slices. See [FIREBASE_SETUP.md](FIREBASE_SETUP.md) for provider and Firestore setup.
For manual development fixtures, [tool/seed_notes.md](tool/seed_notes.md) remains
available, but normal note creation now happens in the Tutor Note Editor.

## AI 학습 도우미 (Gemini API)

학생 노트 화면의 `AI에게 질문` 버튼은 현재 노트 제목·본문, 선택한 문장,
최근 대화를 프로젝트 내부의 FastAPI 서버로 보냅니다. FastAPI 서버만
Gemini API를 호출하므로 API 키는 Flutter 앱과 브라우저에 포함되지 않습니다.
로컬 AI 모델이나 Ollama는 설치하지 않아도 됩니다.

### 1. Gemini API 키 발급

1. [Google AI Studio](https://aistudio.google.com/apikey)에 로그인합니다.
2. API 키를 생성하고 복사합니다.
3. 키를 Git에 커밋하거나 Flutter의 `--dart-define`에 넣지 않습니다.

노트와 질문 내용은 답변 생성을 위해 Google Gemini API로 전송됩니다. 실제
서비스에서는 개인정보나 민감한 학습 자료 처리 정책을 별도로 안내해야 합니다.

### 2. 백엔드 환경변수와 실행

```bash
cd backend
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env
uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
```

`backend/.env` 예시:

```dotenv
GEMINI_API_KEY=발급받은_API_키
GEMINI_MODEL=gemini-3.5-flash-lite
GEMINI_BASE_URL=https://generativelanguage.googleapis.com
GEMINI_TIMEOUT_SECONDS=45
ALLOWED_ORIGINS=http://localhost:*,http://127.0.0.1:*,https://tugether-a3dea.web.app
```

`GEMINI_MODEL`은 Google AI Studio에서 사용할 수 있는 다른 모델명으로 변경할
수 있습니다.

상태 확인:

```bash
curl http://127.0.0.1:8000/health
```

백엔드 테스트:

```bash
pip install -r requirements-dev.txt
pytest -q
```

### 3. Flutter 프론트엔드 실행

Web:

```bash
flutter pub get
flutter run -d chrome \
  --dart-define=AI_API_BASE_URL=http://127.0.0.1:8000
```

Android 에뮬레이터는 기본값으로 호스트 PC의 `10.0.2.2:8000`을 사용하므로
다음처럼 실행할 수 있습니다.

```bash
flutter run -d emulator-5554
```

실제 Android 기기는 PC와 같은 네트워크에 연결한 뒤 PC의 로컬 IP를 지정합니다.

```bash
flutter run -d <DEVICE_ID> \
  --dart-define=AI_API_BASE_URL=http://192.168.0.10:8000
```

개발 빌드에서만 HTTP 연결을 허용하며, 배포 환경에서는 FastAPI 서버를 HTTPS로
공개하고 해당 주소로 `AI_API_BASE_URL`을 설정해야 합니다. Firebase Hosting의
Web 앱은 사용자 PC의 `127.0.0.1`에 있는 서버를 직접 사용할 수 없습니다.

### 4. AI 연결 문제 확인

1. `backend/.env`의 `GEMINI_API_KEY`가 실제 발급 키인지 확인합니다.
2. FastAPI의 `/health`에서 `apiKeyConfigured`가 `true`인지 확인합니다.
3. 사용 모델이 현재 계정에서 활성화되어 있는지 Google AI Studio에서 확인합니다.
4. 무료 요청 한도에 도달하지 않았는지 확인합니다.
5. Web은 CORS의 `ALLOWED_ORIGINS`에 현재 주소가 포함됐는지 확인합니다.
6. 실제 기기는 FastAPI 주소에 접근할 수 있는지 확인합니다.
7. 앱 실행 시 `AI_API_BASE_URL`의 프로토콜·IP·포트를 확인합니다.

서버가 꺼져 있거나 응답 시간이 초과돼도 앱은 종료되지 않으며, 채팅창에 한국어
오류 안내를 표시합니다.

### 5. 사용 서비스 및 오픈소스

- Gemini API: Google의 클라우드 AI 서비스이며 오픈소스 모델이 아닙니다.
- FastAPI: MIT License
- httpx: BSD-3-Clause License


## 캘린더 (table_calendar + Nager.Date 공휴일 API)

홈의 `캘린더` 탭과 클래스 메뉴의 `일정`에서 월 달력을 볼 수 있습니다. 달력에는
세 가지가 표시됩니다.

- 공휴일: 오픈소스 공휴일 API인 Nager.Date에서 받아온 한국 공휴일
- 퀴즈 마감: 튜터가 퀴즈에 정한 마감일
- 클래스 일정: 튜터가 클래스 캘린더에 등록한 일정 (스터디 모임, 시험일 등)

### 1. 화면과 진입 위치

- 전체 캘린더 `/calendar`: 내가 속한 모든 클래스의 일정을 한 달력에 모아
  보여줍니다. 모바일·태블릿은 하단 탭 `홈 · 캘린더 · 마이`, PC는 홈 상단의
  달력 아이콘으로 들어갑니다. 보기 전용입니다.
- 클래스 캘린더 `/classes/:classId/calendar`: 그 클래스의 일정만 보여줍니다.
  해당 클래스의 튜터에게는 `일정 추가` 버튼이 보이고, 목록의 일정을 눌러
  수정·삭제할 수 있습니다.
- 날짜를 누르면 달력 아래에 그날의 목록이 나옵니다. 퀴즈 마감을 누르면
  학생은 퀴즈 풀기로, 튜터는 퀴즈 편집으로 이동합니다.
- 퀴즈 마감일은 퀴즈 편집 화면의 `마감일` 칸에서 정합니다. 마감일은 안내용이며,
  지난 뒤에도 학생은 퀴즈를 풀 수 있습니다. 게시된 퀴즈만 달력에 나옵니다.

### 2. 공휴일 API (Nager.Date)

```text
GET https://date.nager.at/api/v3/PublicHolidays/{연도}/KR
```

- API 키가 필요 없고, 앱에서 보내는 값은 연도와 국가 코드(`KR`)뿐입니다.
- 화면에 보이는 연도만 요청하며, 한 번 받은 연도는 앱이 켜져 있는 동안 다시
  요청하지 않습니다.
- 요청이 실패해도 달력은 그대로 동작하고, `공휴일 정보를 불러오지 못했어요`
  안내와 `다시 시도` 버튼만 표시됩니다.
- Nager.Date는 주말과 겹친 공휴일을 대체공휴일 날짜로 돌려줍니다. 예를 들어
  2026년 3·1절(일요일)은 3월 2일(월요일)에 표시됩니다.
- 호출 코드: `lib/features/calendar/data/data_sources/holiday_remote_data_source.dart`

### 3. 데이터와 권한 (Firestore)

- 퀴즈 마감일: `classes/{classId}/quizzes/{quizId}`의 `dueAt` (선택, 그날의
  마지막 시각으로 저장)
- 클래스 일정: `classes/{classId}/events/{eventId}` — 제목, 메모, 시작 시각,
  하루 종일 여부, 작성자
- 일정은 클래스 멤버가 읽고, 그 클래스의 튜터만 추가·수정·삭제할 수 있습니다.
- `firestore.rules`를 바꾼 뒤에는 Firebase 콘솔(또는
  `firebase deploy --only firestore:rules`)로 게시해야 일정 기능이 동작합니다.

### 4. 사용 서비스 및 오픈소스

| 이름 | 용도 | 라이선스 |
|---|---|---|
| [table_calendar](https://pub.dev/packages/table_calendar) 3.1.3 | 월 달력 화면 | Apache-2.0 |
| [Nager.Date](https://github.com/nager/Nager.Date) | 공휴일 API (`date.nager.at`) | MIT |
| [intl](https://pub.dev/packages/intl) | 달력의 한국어 요일·날짜 표기 | BSD-3-Clause |
| flutter_localizations (Flutter SDK) | 날짜·시간 선택 창의 한국어 표시 | BSD-3-Clause |
| [http](https://pub.dev/packages/http) | 공휴일 API 호출 | BSD-3-Clause |

`table_calendar`는 3.1.3에 고정되어 있습니다. 3.2 이상은 `intl` 0.20이 필요한데,
이 프로젝트의 Flutter 3.29.3은 `intl` 0.19를 사용하기 때문입니다.


## 구현 상황

### 계정 및 인증
- 이메일 회원가입·로그인
- Google 로그인
- Tutor / Tutee 역할 선택
- Firebase 프로젝트 tugether-a3dea 연결
- Flutter Web 로그인 지원
  
### 클래스
- Tutor 클래스 생성
- 클래스 참여 코드 생성
- Tutee가 코드로 클래스 참여
- Tutor/Tutee별 클래스 화면 분리
- Tutor 화면에서 참여 코드 복사·외부 공유
- Tutor 클래스 대시보드
- 학생별 퀴즈 완료 횟수, 최근 학습 시간, 정답 현황 표시

### Tutor 노트
- 노트 생성·수정·삭제
- Draft 저장, 게시, 게시 취소
- Notion 형태의 자유로운 블록 편집
- 제목 1/2/3, 본문, 코드, 콜아웃, 인용, 이미지, Quick Check 블록
- 블록 추가·삭제·순서 변경
- 기존 블록 수정 시 Block ID 유지
- 노트 PDF 내보내기
  
### Tutee 노트 Reader
- 게시된 노트 목록 및 읽기
- Memo
- 문단 Highlight
- Bookmark
- 자유 필기 및 형광펜
- 텍스트 주석
- 필기 실행 취소·다시 실행
- 기존 노트 콘텐츠와 개인 Annotation 분리 저장
  
### Tutor Quiz
- 퀴즈 목록
- 새 퀴즈 생성·수정·삭제
- Draft 저장
- 게시·게시 취소
- 객관식 문제 여러 개 작성
- 선택지 4개, 정답, 해설 Validation
- 문제 순서 변경
- Local State에서 편집 후 한 번에 Firestore 저장
- 문제별 관련 노트 및 관련 블록 지정
- 초안·게시 노트 모두 선택 가능
- 제목·본문·코드·콜아웃 블록을 관련 학습 위치로 연결
- 마감일 지정(선택): 한국어 날짜 선택 창, 지우기 가능, 목록에 마감일 표시

### Tutee Quiz
- 게시된 퀴즈 목록
- 아직 안 푼 퀴즈와 완료 퀴즈 구분
- 문제별 답 선택
- 즉시 정답·오답 Feedback
- 해설 표시
- 다음 문제 이동
- 완료 화면
- 여러 번 다시 풀기
- 각 풀이를 별도 QuizAttempt로 저장
- 최근 Attempt를 기준으로 완료 상태 표시
- 마감일이 있는 퀴즈는 "12월 28일 (월) 마감 · D-3" / "오늘 마감" / "마감 지남" 표시
  (마감 뒤에도 풀 수 있음)
  
### Quick Check
- Note 안의 Quiz Block이 실제 Quiz Question 참조
- 별도 문제 복사 없이 quizId, questionId만 저장
- Tutor Quiz의 최신 문제 내용 사용
- Note Reader에서 직접 풀이
- 정답 확인·Feedback·Attempt 저장
  
### 오답 관련 노트 이동
- 오답이고 relatedNoteId가 있을 때만 관련 노트 보기 표시
- 기존 Note Reader로 이동
- targetBlockId를 query parameter로 전달
- 렌더링 완료 후 관련 블록으로 자동 스크롤
- 관련 블록을 약 1.6초간 Soft Coral로 강조
- relatedBlockId가 없거나 블록이 삭제된 경우 노트 상단으로 이동
- 노트가 삭제된 경우 기존 안내 화면 표시
- Quick Check에서도 동일하게 동작
- 이동 후에도 Memo·Highlight·Bookmark·필기 유지
  
### 복습 (오답 노트)
- 퀴즈·Quick Check 오답 시 `users/{uid}/reviews/{classId_quizId_questionId}`에 자동 upsert
- 같은 문제를 다시 틀리면 wrongCount 증가, 다시 맞히면 `reviewed`
- 클래스 복습 목록: 요약 카드, 전체 / 복습 필요 / 다시 확인함 필터
- 복습 상세: 내가 고른 답 vs 정답, 해설, 관련 노트 이동, 다시 확인함 표시 / 삭제
- 다시 풀기 세션: 진행바 + n/m, 정답이면 reviewed 처리, QuizAttempt는 저장하지 않음
- 학생 클래스 홈·드로어·홈 요약 카드에 남은 복습 수 표시
- 문제가 삭제·비공개되면 안내 카드 표시 (크래시 없음)

### 홈
- 인사말에 프로필 이름 표시
- 오늘의 요약: 학생은 오늘 푼 퀴즈 수 · 남은 복습 수, 튜터는 작성 중 노트 · 이번 주 게시 수
- 클래스 카드에 최신 게시 노트 제목, ⋯로 클래스 정보 시트
- 검색: 내 클래스 이름 + 게시 노트 제목, 탭하면 이동
- 클래스가 없을 때 안내 화면
- 미구현(TODO): 스터디 탐색, 알림, 동료 학습자 활동, 마이 페이지

### 캘린더
- 월 달력: 이전/다음 달, 좌우 스와이프, `오늘` 버튼, 날짜를 누르면 그날 목록
- 한국 공휴일을 Nager.Date API에서 받아 빨간 날로 표시 (실패 시 안내 + 다시 시도)
- 게시된 퀴즈의 마감일 표시, 눌러서 퀴즈 풀기(학생) / 퀴즈 편집(튜터)로 이동
- 튜터의 클래스 일정 추가·수정·삭제: 제목, 날짜, 시간 지정(선택), 메모
- 학생은 클래스 일정의 제목·시간·메모를 목록에서 바로 확인
- 전체 캘린더는 모든 클래스를 모아 보기 전용, 클래스 캘린더는 그 클래스만
- 달력 칸: 모바일은 종류별 점, 태블릿·PC는 첫 항목 제목과 "+n"
- 하루 안의 순서: 공휴일 → 클래스 일정(시간순) → 퀴즈 마감

### 반응형 (모바일 · 태블릿 · PC)
- 기준: `AppBreakpoints` 하나 (mobile <600 / tablet 600~1199 / desktop ≥1200)
- 모든 로그인 후 화면이 `AppResponsiveScaffold` 가운데 칼럼 사용 (기본 780, 리더 720, 홈 1024)
- 클래스 메뉴: 모바일·태블릿 드로어, PC는 햄버거로 여닫는 280px 사이드바
- 모달 시트: 모바일 전체 너비, 태블릿 좌우 64 여백, PC 가운데 다이얼로그
- 인증 화면: 태블릿·PC에서 가운데 폰 카드
- 홈 클래스 카드 1 / 2 / 3열, 모바일에서 가로 카드는 세로로 쌓기, 터치 높이 48 이상
- 에디터 저장·게시는 하단 고정 바, 노트 리더 ←/→ 키로 이전·다음 노트
- 390×844 / 600×1024 / 1024×1366 / 1440×900 위젯 테스트로 overflow 검증

### 알림 (인앱)
- 튜터가 노트/퀴즈를 게시하면 학생에게, 학생이 참여 코드로 들어오면 튜터에게 알림
- `classes/{classId}/notifications`에 저장, 홈 벨에 안 읽은 개수 배지
- 벨을 누르면 목록 시트, 항목을 누르면 노트 리더 / 퀴즈 목록 / 클래스 홈으로 이동
- 목록을 열면 `users/{uid}.notificationsSeenAt`에 본 시각을 저장해 읽음 처리
- 푸시(FCM)는 아직 없음: 앱이 켜져 있을 때 실시간으로만 보임

### 마이
- 프로필 카드: 이름, 이메일, 역할 배지, 가입일
- 학습 요약: 학생은 참여 클래스 · 푼 퀴즈 · 남은 복습, 튜터는 운영 클래스 · 작성 노트 · 학생 수
- 설정: 이름 수정(클래스 멤버 이름 스냅샷도 갱신), 역할 변경(튜터 ↔ 튜티), 비밀번호 재설정 메일(이메일 계정)
- 개인정보 처리방침 · 서비스 이용약관 · 내 데이터 안내 (앱 내 초안, `policy_texts.dart`에서 수정)
- 로그아웃, 회원 탈퇴(재인증 → 클래스 나가기 → 필기·복습·퀴즈 기록·프로필 삭제 → 계정 삭제)
- 운영 중인 클래스가 있는 튜터는 탈퇴 전에 클래스를 정리하라고 안내
- 홈 하단 탭 "마이"와 PC 아바타 메뉴에서 진입

### Firestore
- Event: classes/{classId}/events/{eventId} — 멤버 읽기, 그 클래스의 튜터만 생성·수정·삭제,
  필드 타입과 길이 검사. 클래스를 삭제하면 일정도 함께 삭제
- Quiz 마감일: `dueAt`은 없거나 null이거나 timestamp여야 함
- Notification: classes/{classId}/notifications — 멤버 읽기, 게시 알림은 튜터만, 참여 알림은 본인만 생성
- 계정 삭제: 본인 프로필·quizAttempts 삭제 허용, 멤버가 나갈 때 memberCount −1 허용
- Review:
  - users/{uid}/reviews/{classId_quizId_questionId}
  - 본인만 읽기·쓰기, 튜터 읽기 불가
  - 생성 시 wrongCount 1, 수정 시 wrongCount 감소 불가
- 규칙 테스트: `firestore_rules_test/` (classMemberships, members, quizAttempts, reviews,
  profile, memberCount, notifications, quiz dueAt, events)
- Quiz:
  - classes/{classId}/quizzes/{quizId}
  - classes/{classId}/quizzes/{quizId}/questions/{questionId}
- Attempt:
  - users/{uid}/quizAttempts/{attemptId}
- Tutor만 Quiz/Question 변경 가능
- Tutee는 게시된 Quiz만 조회 가능
- 자신의 Attempt만 생성·조회 가능
- Tutor는 담당 클래스의 학습 현황 조회 가능
