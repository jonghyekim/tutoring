# StudyTogether

A maintainable Flutter + Firebase learning app based on the StudyTogether Figma
design. The current implementation covers onboarding, authentication,
Tutor/Tutee role selection, the responsive mobile/web home, real Firestore class
creation/joining, and the student class-home experience.
The published-note flow is also connected end to end: class notes, a block-based
reader, and private memo/highlight/bookmark annotations.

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
Until the tutor editor is implemented, use [tool/seed_notes.md](tool/seed_notes.md)
to add a development-only sample note.
