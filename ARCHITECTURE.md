# StudyTogether architecture

## Implemented scope

The currently implemented Figma flow includes:

1. Onboarding
2. Email and Google authentication; Apple client flow remains ready for provider setup
3. Tutor/Tutee role selection persisted to Firestore
4. Responsive authenticated home (mobile and web)
5. Learning summary, class cards, discovery card, activity strip, and home nav
6. Firestore-backed class list, create, and invite-code join flows
7. Responsive student class home and class drawer
8. Real-time published notes list and block-based note reader
9. User-owned memo, paragraph highlight, and bookmark annotations
10. Role-aware tutor class home and note management
11. Local-state Tutor Note Editor with batched Note/Block/Quick Check writes
12. Tutor Quiz list and local-state multi-question Quiz Editor
13. Draft/published Quiz lifecycle and Note-to-Quiz question references
14. Tutee Quiz sessions with immediate client-side feedback
15. User-owned QuizAttempt history and interactive Note Quick Checks

The home watches the signed-in user's `classMemberships` stream through the domain
`ClassRepository` contract. Creating a class and joining by invite code update the
class, member, and user membership documents atomically.

Quiz submission/scoring, attempts, review, class settings, and MY features remain
extension points for later iterations. Tutor-authored Quick Check content is
displayed in the reader, but solving and grading remain disabled.

## Dependency direction

```text
presentation -> domain <- data
```

- `presentation` owns screens, Riverpod controllers, UI state, and navigation.
- `domain` owns Firebase-independent entities and repository contracts.
- `data` owns Firebase SDK calls, DTO mapping, and repository implementations.
- `core` contains app-wide routing, theme tokens, Firebase paths, errors, and widgets.

Firebase types must not cross the data layer. Firestore `Timestamp` values are
converted to `DateTime` by DTOs before reaching domain or presentation code.

## Authentication and profile state

Authentication identity and app profile are deliberately separate:

- Firebase Auth: `uid`, `email`, authentication providers
- `users/{uid}`: `name`, `role`, `profileImageUrl`, `createdAt`

`UserRole` is the single serialization authority for `tutor` and `tutee`.
Screens do not compare role strings. Authentication succeeds independently of profile
loading. Role selection creates the user's Firestore profile when needed, persists the
role, and mirrors it in Riverpod for immediate UI use.

## Firestore query design

The proposed nested collections fit these reads well:

- class notes: `classes/{classId}/notes`
- quiz questions: `classes/{classId}/quizzes/{quizId}/questions`
- personal annotations: `users/{uid}/annotations`
- personal reviews: `users/{uid}/reviews`

“My classes” uses a user-scoped membership index. Querying every
`classes/{classId}/members/{uid}` path is not efficient from the client, so class
create/join writes both:

```text
classes/{classId}/members/{uid}
users/{uid}/classMemberships/{classId}
```

The user-scoped membership document contains `classId`, `role`, `joinedAt`, and a
small display snapshot. Creation uses a batch and joining uses a transaction so the
class count and membership records remain consistent.

Tutor notes and tutee-owned annotations remain separate documents. Personal edits
must never update the tutor's source note.

Published note reads use:

```text
classes/{classId}/notes             status == published, week descending
classes/{classId}/notes/{noteId}/blocks  order ascending
users/{uid}/annotations             noteId == selected note
```

`NoteStatus`, `NoteBlockType`, and `AnnotationType` are the serialization
authorities; presentation code does not compare stored strings. Bookmark records
reuse `AnnotationType.bookmark` because their lifetime, owner, and note lookup are
identical to memo and highlight records. Paragraph highlighting stores both the
full selected text and offsets so a future selection UI does not require a schema
migration.

The note editor keeps metadata, blocks, order, dirty state, and Quick Check drafts in
a Riverpod `StateNotifier`. Firestore is written only when Save/Publish is chosen.
An inline Quick Check is created with the note, while a reference to an existing
quiz is never copied, overwritten, or deleted by note persistence. A quiz block
stores only `quizId` and `questionId`; the latest question body lives under:

```text
classes/{classId}/quizzes/{quizId}/questions/{questionId}
```

The Quiz Editor follows the same boundary: `QuizEditorController` owns unsaved
local state, `QuizRepository` is the domain contract, and
`QuizRemoteDataSource` writes a quiz plus all of its questions atomically with a
Firestore `WriteBatch`. Quiz and question collections are:

```text
classes/{classId}/quizzes/{quizId}
classes/{classId}/quizzes/{quizId}/questions/{questionId}
```

`QuizStatus` and `QuizQuestionType` are the serialization authorities. Quiz
questions currently support `multipleChoice` only; a published quiz requires at
least one complete question with four choices, one answer, and an explanation.

Tutee answers remain in `QuizSessionController` local state while a quiz is in
progress. The controller grades against `QuizQuestion.correctOptionIndex` and
writes one immutable attempt only after the final answer. A one-question Note
Quick Check uses the same controller and question entity, but stores its attempt
immediately after checking the answer. Attempt history is user-owned:

```text
users/{uid}/quizAttempts/{attemptId}
```

`QuizAttemptRepository` is separate from `QuizRepository`: the former owns a
learner's repeated results, while the latter owns tutor-authored source content.
Presentation code does not import Firestore and every retry creates a new attempt
document instead of overwriting an earlier result.

Publishing only changes the shared note's `NoteStatus`. The existing tutee
`watchPublishedNotes` stream therefore adds and removes the note automatically.
Tutor edits and deletes never write to `users/{uid}/annotations`.

## Next implementation slices

Recommended order:

1. Firestore rules emulator tests
2. Review generation from incorrect answers
3. Tutor-side quiz analytics
4. Class settings, member management, and MY screen

Introduce UseCase classes only for operations with rules spanning repositories,
such as joining a class by code or submitting a quiz.
