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
Check blocks.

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

Firebase Authentication and the Seoul-region Firestore database are connected to
`tugether-a3dea`. Class creation and invite-code joining use the signed-in user's
real Firestore data; no preview classes are inserted automatically. Email/password
and Google sign-in are enabled for web registration and login.

See [ARCHITECTURE.md](ARCHITECTURE.md) for boundaries and the recommended next
slices. See [FIREBASE_SETUP.md](FIREBASE_SETUP.md) for provider and Firestore setup.
For manual development fixtures, [tool/seed_notes.md](tool/seed_notes.md) remains
available, but normal note creation now happens in the Tutor Note Editor.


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
  
### Firestore
- Quiz:
  - classes/{classId}/quizzes/{quizId}
  - classes/{classId}/quizzes/{quizId}/questions/{questionId}
- Attempt:
  - users/{uid}/quizAttempts/{attemptId}
- Tutor만 Quiz/Question 변경 가능
- Tutee는 게시된 Quiz만 조회 가능
- 자신의 Attempt만 생성·조회 가능
- Tutor는 담당 클래스의 학습 현황 조회 가능
