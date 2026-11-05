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
