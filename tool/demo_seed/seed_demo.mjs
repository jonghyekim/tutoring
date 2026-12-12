// Fills the Firebase project with demo accounts, classes, notes, quizzes,
// events and learner records, for screenshots and recordings.
//
//   DEMO_PASSWORD=... node tool/demo_seed/seed_demo.mjs data
//   DEMO_PASSWORD=... node tool/demo_seed/seed_demo.mjs video /path/to/lecture.mp4
//
// It signs in as each demo account and writes through the Firestore REST API,
// so the published security rules apply exactly as they do in the app; no
// admin key is involved. Document ids are fixed, so running it again updates
// the same documents instead of adding copies. To remove the demo data, sign
// in to the app as each demo account: tutors delete their classes, then every
// account uses 마이 > 계정 삭제.
import { readFile } from 'node:fs/promises';
import { basename } from 'node:path';

import { accounts, annotations, attempts, classes, reviews, video } from './demo_data.mjs';

const PROJECT = 'tugether-a3dea';
// The web API key from lib/firebase_options.dart; it only identifies the project.
const API_KEY = 'AIzaSyBQBNExvjpRLb6dAok3H22A9LHHGnmYY78';
const BACKEND = process.env.AI_API_BASE_URL ?? 'http://127.0.0.1:8000';
const PASSWORD = process.env.DEMO_PASSWORD;
// Set by `firebase emulators:exec`: a dry run against the local rules file,
// with made-up sign-ins, that touches nothing in the real project.
const EMULATOR = process.env.FIRESTORE_EMULATOR_HOST;
const DOCUMENTS = EMULATOR
  ? `http://${EMULATOR}/v1/projects/${process.env.GCLOUD_PROJECT ?? PROJECT}/databases/(default)/documents`
  : `https://firestore.googleapis.com/v1/projects/${PROJECT}/databases/(default)/documents`;

class Timestamp {
  constructor(iso) {
    this.iso = new Date(iso).toISOString();
  }
}
class Double {
  constructor(value) {
    this.value = value;
  }
}
const ts = (iso) => (iso == null ? null : new Timestamp(iso));

function encode(value) {
  if (value === null || value === undefined) return { nullValue: null };
  if (value instanceof Timestamp) return { timestampValue: value.iso };
  if (value instanceof Double) return { doubleValue: value.value };
  if (typeof value === 'boolean') return { booleanValue: value };
  if (typeof value === 'number') {
    return Number.isInteger(value) ? { integerValue: String(value) } : { doubleValue: value };
  }
  if (typeof value === 'string') return { stringValue: value };
  if (Array.isArray(value)) return { arrayValue: { values: value.map(encode) } };
  return { mapValue: { fields: encodeFields(value) } };
}

const encodeFields = (object) =>
  Object.fromEntries(Object.entries(object).map(([key, value]) => [key, encode(value)]));

const documentUrl = (path) => `${DOCUMENTS}/${path.split('/').map(encodeURIComponent).join('/')}`;

async function exists(session, path) {
  const response = await fetch(documentUrl(path), {
    headers: { Authorization: `Bearer ${session.token}` },
  });
  if (response.status === 404) return false;
  if (!response.ok) throw new Error(`GET ${path}: ${response.status} ${await response.text()}`);
  return true;
}

/** Creates or replaces a document; with [mask] only those fields change. */
async function write(session, path, data, mask) {
  const query = mask ? `?${mask.map((field) => `updateMask.fieldPaths=${field}`).join('&')}` : '';
  const response = await fetch(documentUrl(path) + query, {
    method: 'PATCH',
    headers: { Authorization: `Bearer ${session.token}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({ fields: encodeFields(data) }),
  });
  if (!response.ok) {
    throw new Error(`WRITE ${path} as ${session.name}: ${response.status} ${await response.text()}`);
  }
  written++;
}
let written = 0;

async function identity(method, body) {
  const response = await fetch(
    `https://identitytoolkit.googleapis.com/v1/accounts:${method}?key=${API_KEY}`,
    { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body) },
  );
  return { ok: response.ok, body: await response.json() };
}

/** Signs the demo account in, creating it the first time. */
async function signIn(account) {
  if (EMULATOR) {
    // The emulator accepts an unsigned token and only reads the uid from it.
    const uid = `demo-${account.email.split('@')[0]}`;
    const part = (value) => Buffer.from(JSON.stringify(value)).toString('base64url');
    const token = `${part({ alg: 'none', typ: 'JWT' })}.${part({ sub: uid, user_id: uid })}.`;
    return { ...account, uid, token };
  }
  const credentials = { email: account.email, password: PASSWORD, returnSecureToken: true };
  let result = await identity('signUp', credentials);
  let created = result.ok;
  if (!result.ok && result.body.error?.message === 'EMAIL_EXISTS') {
    result = await identity('signInWithPassword', credentials);
  }
  if (!result.ok) throw new Error(`${account.email}: ${JSON.stringify(result.body.error)}`);
  if (created) {
    await identity('update', { idToken: result.body.idToken, displayName: account.name });
  }
  console.log(`${created ? 'created' : 'signed in'}  ${account.email}  (${account.name})`);
  return { ...account, uid: result.body.localId, token: result.body.idToken };
}

async function signInAll() {
  if (!EMULATOR && (!PASSWORD || PASSWORD.length < 8)) {
    throw new Error('Set DEMO_PASSWORD (8+ characters) to the demo accounts\' password.');
  }
  const sessions = {};
  for (const [key, account] of Object.entries(accounts)) {
    sessions[key] = await signIn(account);
  }
  return sessions;
}

const publishedNotes = (studyClass) => studyClass.notes.filter((note) => note.status === 'published');

/** The class fields the app keeps in classes/{id} and copies into memberships. */
const classFields = (studyClass, tutor, memberCount) => ({
  title: studyClass.title,
  category: studyClass.category,
  description: studyClass.description,
  tutorId: tutor.uid,
  tutorName: tutor.name,
  inviteCode: studyClass.inviteCode,
  memberCount,
  noteCount: publishedNotes(studyClass).length,
  createdAt: ts(studyClass.createdAt),
  updatedAt: ts(studyClass.createdAt),
});

async function notify(session, classId, id, fields) {
  // Notifications cannot be edited, so one that is already there stays.
  const path = `classes/${classId}/notifications/${id}`;
  if (await exists(session, path)) return;
  await write(session, path, { classId, actorId: session.uid, actorName: session.name, ...fields });
}

async function seedClass(studyClass, sessions) {
  const tutor = sessions[studyClass.tutor];
  const classPath = `classes/${studyClass.id}`;
  const finalCount = 1 + studyClass.members.length;
  console.log(`\n${studyClass.title}`);

  // The rules only let a class be created with one member; the count is
  // raised after the students joined.
  if (!(await exists(tutor, classPath))) {
    await write(tutor, classPath, classFields(studyClass, tutor, 1));
  }
  await write(tutor, `${classPath}/members/${tutor.uid}`, {
    uid: tutor.uid,
    role: 'tutor',
    name: tutor.name,
    joinedAt: ts(studyClass.createdAt),
  });
  await write(tutor, `users/${tutor.uid}/classMemberships/${studyClass.id}`, {
    classId: studyClass.id,
    role: 'tutor',
    ...classFields(studyClass, tutor, finalCount),
    joinedAt: ts(studyClass.createdAt),
  });

  for (const note of studyClass.notes) {
    const notePath = `${classPath}/notes/${note.id}`;
    await write(tutor, notePath, {
      classId: studyClass.id,
      title: note.title,
      summary: note.summary,
      week: note.week,
      authorId: tutor.uid,
      status: note.status,
      createdAt: ts(note.createdAt),
      updatedAt: ts(note.updatedAt ?? note.publishedAt ?? note.createdAt),
      publishedAt: ts(note.publishedAt),
    });
    for (const [order, block] of note.blocks.entries()) {
      await write(tutor, `${notePath}/blocks/${block.id}`, {
        noteId: note.id,
        type: block.type,
        order,
        content: block.content,
        language: block.language ?? null,
        quizId: block.quizId ?? null,
        questionId: block.questionId ?? null,
      });
    }
    if (note.status === 'published') {
      await notify(tutor, studyClass.id, `demo-${note.id}`, {
        type: 'notePublished',
        title: '새 노트가 게시됐어요',
        body: note.title,
        targetId: note.id,
        createdAt: ts(note.publishedAt),
      });
    }
  }
  console.log(`  notes     ${studyClass.notes.length}`);

  for (const quiz of studyClass.quizzes) {
    const quizPath = `${classPath}/quizzes/${quiz.id}`;
    await write(tutor, quizPath, {
      classId: studyClass.id,
      title: quiz.title,
      description: quiz.description,
      createdBy: tutor.uid,
      status: quiz.status,
      questionCount: quiz.questions.length,
      createdAt: ts(quiz.createdAt),
      updatedAt: ts(quiz.publishedAt ?? quiz.createdAt),
      publishedAt: ts(quiz.publishedAt),
      noteId: null,
      dueAt: ts(quiz.dueAt),
    });
    for (const [order, question] of quiz.questions.entries()) {
      await write(tutor, `${quizPath}/questions/${question.id}`, {
        quizId: quiz.id,
        type: 'multipleChoice',
        prompt: question.prompt,
        options: question.options,
        correctOptionIndex: question.correct,
        correctAnswer: question.correct,
        explanation: question.explanation,
        order,
        relatedNoteId: question.note,
        relatedBlockId: question.block,
      });
    }
    if (quiz.status === 'published') {
      await notify(tutor, studyClass.id, `demo-${quiz.id}`, {
        type: 'quizPublished',
        title: '새 퀴즈가 게시됐어요',
        body: quiz.title,
        targetId: quiz.id,
        createdAt: ts(quiz.publishedAt),
      });
    }
  }
  console.log(`  quizzes   ${studyClass.quizzes.length}`);

  for (const event of studyClass.events) {
    await write(tutor, `${classPath}/events/${event.id}`, {
      classId: studyClass.id,
      title: event.title,
      memo: event.memo,
      startAt: ts(event.startAt),
      allDay: event.allDay,
      createdBy: tutor.uid,
      createdAt: ts(studyClass.createdAt),
      updatedAt: ts(studyClass.createdAt),
    });
  }
  console.log(`  events    ${studyClass.events.length}`);

  for (const member of studyClass.members) {
    const student = sessions[member.who];
    await write(student, `${classPath}/members/${student.uid}`, {
      uid: student.uid,
      role: 'tutee',
      name: student.name,
      joinedAt: ts(member.joinedAt),
    });
    await write(student, `users/${student.uid}/classMemberships/${studyClass.id}`, {
      classId: studyClass.id,
      role: 'tutee',
      ...classFields(studyClass, tutor, finalCount),
      joinedAt: ts(member.joinedAt),
    });
    await notify(student, studyClass.id, `demo-join-${member.who}`, {
      type: 'memberJoined',
      title: '새 학생이 참여했어요',
      body: `${student.name}님이 클래스에 들어왔어요.`,
      targetId: student.uid,
      createdAt: ts(member.joinedAt),
    });
  }
  await write(
    tutor,
    classPath,
    { memberCount: finalCount, noteCount: publishedNotes(studyClass).length, updatedAt: ts(new Date().toISOString()) },
    ['memberCount', 'noteCount', 'updatedAt'],
  );
  console.log(`  members   ${finalCount}`);
}

const findClass = (classId) => classes.find((studyClass) => studyClass.id === classId);
const findQuiz = (classId, quizId) => findClass(classId).quizzes.find((quiz) => quiz.id === quizId);

async function seedAttempts(sessions) {
  let added = 0;
  for (const attempt of attempts) {
    const student = sessions[attempt.who];
    const path = `users/${student.uid}/quizAttempts/${attempt.id}`;
    // Attempts are immutable in the rules; one that is already there stays.
    if (await exists(student, path)) continue;
    const quiz = findQuiz(attempt.classId, attempt.quizId);
    const start = new Date(attempt.startedAt).getTime();
    const end = new Date(attempt.completedAt).getTime();
    const picked = Object.entries(attempt.picks);
    const answers = picked.map(([questionId, selected], index) => {
      const question = quiz.questions.find((item) => item.id === questionId);
      const answeredAt = new Date(start + ((end - start) * (index + 1)) / picked.length);
      return {
        questionId,
        selectedAnswer: selected,
        isCorrect: selected === question.correct,
        answeredAt: ts(answeredAt.toISOString()),
      };
    });
    await write(student, path, {
      id: attempt.id,
      userId: student.uid,
      classId: attempt.classId,
      quizId: attempt.quizId,
      noteId: attempt.noteId,
      startedAt: ts(attempt.startedAt),
      completedAt: ts(attempt.completedAt),
      totalQuestions: answers.length,
      correctCount: answers.filter((answer) => answer.isCorrect).length,
      answers,
    });
    added++;
  }
  console.log(`\nquiz attempts  ${added} added, ${attempts.length - added} already there`);
}

const cardFields = (card) => ({
  ...card,
  stability: new Double(card.stability),
  difficulty: new Double(card.difficulty),
});

async function seedReviews(sessions) {
  const cards = JSON.parse(await readFile(new URL('./fsrs_cards.json', import.meta.url), 'utf8'));
  for (const review of reviews) {
    const student = sessions[review.who];
    const quiz = findQuiz(review.classId, review.quizId);
    const question = quiz.questions.find((item) => item.id === review.questionId);
    const id = `${review.classId}_${review.quizId}_${review.questionId}`;
    const path = `users/${student.uid}/reviews/${id}`;
    const history = cards[review.key];
    const fields = (state) => ({
      userId: student.uid,
      classId: review.classId,
      quizId: review.quizId,
      questionId: review.questionId,
      noteId: question.note,
      blockId: question.block,
      topic: quiz.title,
      prompt: question.prompt,
      lastSelectedOptionIndex: review.picked,
      status: state.status,
      wrongCount: state.wrongCount,
      createdAt: ts(state.createdAt),
      updatedAt: ts(state.updatedAt),
      fsrsCard: cardFields(state.fsrsCard),
      nextReviewAt: ts(state.nextReviewAt),
    });
    // The rules want a new item to start at one wrong answer, as in the app.
    if (!(await exists(student, path))) await write(student, path, fields(history.first));
    await write(student, path, fields(history.last));
  }
  console.log(`reviews        ${reviews.length}`);
}

async function seedAnnotations(sessions) {
  for (const annotation of annotations) {
    const student = sessions[annotation.who];
    const note = findClass(annotation.classId).notes.find((item) => item.id === annotation.noteId);
    const block = note.blocks.find((item) => item.id === annotation.blockId);
    const wholeBlock = annotation.type === 'highlight';
    await write(student, `users/${student.uid}/annotations/${annotation.id}`, {
      userId: student.uid,
      classId: annotation.classId,
      noteId: annotation.noteId,
      blockId: annotation.blockId,
      type: annotation.type,
      content: annotation.content ?? '',
      selectedText: wholeBlock ? block.content : annotation.selectedText ?? null,
      startOffset: wholeBlock ? 0 : null,
      endOffset: wholeBlock ? block.content.length : null,
      createdAt: ts(annotation.at),
      updatedAt: ts(annotation.at),
      strokes: [],
      positionX: null,
      positionY: null,
    });
  }
  console.log(`annotations    ${annotations.length}`);
}

async function seedData() {
  const sessions = await signInAll();
  for (const session of Object.values(sessions)) {
    await write(session, `users/${session.uid}`, {
      email: session.email,
      name: session.name,
      role: session.role,
      profileImageUrl: null,
      createdAt: ts(session.joined),
    });
  }
  for (const studyClass of classes) await seedClass(studyClass, sessions);
  await seedAttempts(sessions);
  await seedReviews(sessions);
  await seedAnnotations(sessions);
  console.log(`\ndone: ${written} documents written`);
}

/** Sends the file to the backend, then lists it in the class as its tutor. */
async function seedVideo(filePath) {
  if (!filePath) throw new Error('Usage: seed_demo.mjs video /path/to/lecture.mp4');
  const sessions = await signInAll();
  const studyClass = findClass(video.classId);
  const tutor = sessions[studyClass.tutor];
  const bytes = await readFile(filePath);
  const response = await fetch(
    `${BACKEND}/api/videos?fileName=${encodeURIComponent(basename(filePath))}`,
    { method: 'POST', headers: { 'Content-Type': 'application/octet-stream' }, body: bytes },
  );
  if (response.status !== 201) {
    throw new Error(`upload failed: ${response.status} ${await response.text()}`);
  }
  const info = await response.json();
  await write(tutor, `classes/${video.classId}/videos/demo-lecture`, {
    classId: video.classId,
    title: video.title,
    description: video.description,
    fileId: info.id,
    fileName: info.fileName,
    sizeBytes: info.sizeBytes,
    durationSeconds: info.durationSeconds == null ? null : new Double(info.durationSeconds),
    width: info.width,
    height: info.height,
    hasAudio: info.hasAudio,
    hasThumbnail: info.hasThumbnail,
    createdBy: tutor.uid,
    createdAt: ts(video.createdAt),
    updatedAt: ts(video.createdAt),
  });
  console.log(`video ${info.id}  ${info.fileName}  ${info.durationSeconds}s  ${info.width}x${info.height}`);
}

const [command, argument] = process.argv.slice(2);
const run = command === 'video' ? () => seedVideo(argument) : command === 'data' ? seedData : null;
if (!run) {
  console.error('Usage: DEMO_PASSWORD=... node tool/demo_seed/seed_demo.mjs data | video <file>');
  process.exit(2);
}
run().catch((error) => {
  console.error(`\nstopped: ${error.message}`);
  process.exit(1);
});
