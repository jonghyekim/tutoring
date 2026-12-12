// Demo content for screenshots and recordings. Everything here is made up.
// seed_demo.mjs writes it into Firestore through the same documents the app
// itself creates; nothing in lib/ reads this file.

/** Local (KST) time as an ISO string. */
export const kst = (date, time = '00:00:00') => `${date}T${time}+09:00`;

export const accounts = {
  jiwoo: { name: '한지우', role: 'tutor', email: 'demo.jiwoo@example.com', joined: kst('2026-11-20', '10:00:00') },
  taeho: { name: '윤태호', role: 'tutor', email: 'demo.taeho@example.com', joined: kst('2026-11-18', '09:00:00') },
  seoyeon: { name: '박서연', role: 'tutee', email: 'demo.seoyeon@example.com', joined: kst('2026-11-24', '19:30:00') },
  doyun: { name: '이도윤', role: 'tutee', email: 'demo.doyun@example.com', joined: kst('2026-11-25', '08:10:00') },
  haeun: { name: '최하은', role: 'tutee', email: 'demo.haeun@example.com', joined: kst('2026-12-08', '22:40:00') },
};

const h2 = (id, content) => ({ id, type: 'heading2', content });
const p = (id, content) => ({ id, type: 'paragraph', content });
const code = (id, content) => ({ id, type: 'code', content, language: 'python' });
const quote = (id, content) => ({ id, type: 'quote', content });
const callout = (id, content) => ({ id, type: 'callout', content });
const quickCheck = (id, quizId, questionId) => ({
  id,
  type: 'quiz',
  content: 'Quick Check',
  quizId,
  questionId,
});

const python = {
  id: 'demo-python',
  tutor: 'jiwoo',
  title: '파이썬 기초 스터디',
  category: '프로그래밍',
  description: '파이썬을 처음 배우는 사람을 위한 6주 스터디예요. 매주 노트와 퀴즈로 복습해요.',
  inviteCode: 'STUDY-PY7K2M',
  createdAt: kst('2026-11-23', '10:00:00'),
  members: [
    { who: 'seoyeon', joinedAt: kst('2026-11-24', '19:40:00') },
    { who: 'doyun', joinedAt: kst('2026-11-25', '08:15:00') },
    { who: 'haeun', joinedAt: kst('2026-12-08', '22:45:00') },
  ],
  notes: [
    {
      id: 'note-w1',
      week: 1,
      title: '변수와 자료형',
      summary: '값에 이름을 붙이는 변수와, 파이썬의 기본 자료형 네 가지를 정리해요.',
      status: 'published',
      createdAt: kst('2026-11-29', '15:00:00'),
      publishedAt: kst('2026-11-30', '20:00:00'),
      blocks: [
        h2('b01', '변수는 값에 붙이는 이름표'),
        p('b02', '변수는 값을 담는 상자라기보다 값에 붙이는 이름표에 가깝습니다. = 기호는 "같다"가 아니라, 오른쪽 값에 왼쪽 이름을 붙인다는 뜻입니다.'),
        code('b03', 'name = "서연"\nage = 21\nheight = 162.5\nis_student = True'),
        p('b04', '변수 이름은 영문자, 숫자, 밑줄(_)로 만들 수 있지만 숫자로 시작할 수는 없습니다. 무엇을 담았는지 알 수 있는 이름을 붙이는 것이 좋습니다.'),
        quickCheck('b05', 'quiz-w1', 'q1'),
        h2('b06', '기본 자료형 네 가지'),
        p('b07', '정수는 int, 소수는 float, 문자열은 str, 참과 거짓은 bool입니다. type() 함수로 값의 자료형을 확인할 수 있습니다.'),
        code('b08', "print(type(age))      # <class 'int'>\nprint(type(height))   # <class 'float'>\nprint(type(name))     # <class 'str'>"),
        callout('b09', '문자열 "21"과 정수 21은 다른 값입니다. 계산하려면 int("21")처럼 자료형을 바꿔야 해요.'),
      ],
    },
    {
      id: 'note-w2',
      week: 2,
      title: '조건문 if',
      summary: '조건에 따라 다른 코드를 실행하는 if, elif, else를 배워요.',
      status: 'published',
      createdAt: kst('2026-12-01', '18:00:00'),
      publishedAt: kst('2026-12-02', '21:00:00'),
      blocks: [
        h2('b01', '조건에 따라 갈라지는 길'),
        p('b02', 'if 문은 조건이 참일 때만 들여쓴 코드를 실행합니다. 파이썬은 중괄호 대신 들여쓰기 4칸으로 코드 묶음을 구분합니다.'),
        code('b03', 'score = 85\n\nif score >= 90:\n    print("A")\nelif score >= 80:\n    print("B")\nelse:\n    print("C")'),
        quote('b04', '조건은 위에서부터 차례로 검사하고, 처음으로 참이 된 한 곳만 실행한다.'),
        h2('b05', '비교 연산자와 논리 연산자'),
        p('b06', '==는 같다, !=는 다르다를 뜻합니다. and는 두 조건이 모두 참일 때, or는 하나만 참이어도 참이 됩니다.'),
        code('b07', 'x = 7\nprint(x > 5 and x < 10)   # True\nprint(x < 5 or x == 7)    # True'),
        callout('b08', '=는 값을 넣는 기호이고, ==는 두 값이 같은지 묻는 기호입니다. 조건문에 =를 쓰면 오류가 납니다.'),
      ],
    },
    {
      id: 'note-w3',
      week: 3,
      title: '반복문 for와 while',
      summary: '같은 일을 여러 번 시키는 두 가지 방법과 range() 사용법을 정리해요.',
      status: 'published',
      createdAt: kst('2026-12-04', '20:00:00'),
      publishedAt: kst('2026-12-05', '16:30:00'),
      blocks: [
        h2('b01', 'for 문: 정해진 횟수만큼'),
        p('b02', 'for 문은 리스트나 range()처럼 여러 값이 들어 있는 묶음에서 값을 하나씩 꺼내며 반복합니다.'),
        code('b03', 'for i in range(1, 6):\n    print(i, "번째 반복")'),
        callout('b04', 'range(1, 6)은 1부터 5까지입니다. 끝 숫자 6은 포함되지 않아요.'),
        quickCheck('b05', 'quiz-w3', 'q2'),
        h2('b06', 'while 문: 조건이 참인 동안'),
        p('b07', 'while 문은 조건이 참인 동안 계속 반복합니다. 반복 안에서 조건을 바꿔 주지 않으면 끝나지 않는 무한 반복이 됩니다.'),
        code('b08', 'count = 3\nwhile count > 0:\n    print(count)\n    count -= 1\nprint("출발!")'),
        h2('b09', 'break와 continue'),
        p('b10', 'break는 반복을 즉시 끝내고, continue는 이번 차례만 건너뛰고 다음 반복으로 넘어갑니다.'),
      ],
    },
    {
      id: 'note-w4',
      week: 4,
      title: '함수',
      summary: '반복되는 코드를 하나로 묶는 함수. 정의하는 법, 매개변수, 반환값까지 정리해요.',
      status: 'published',
      createdAt: kst('2026-12-08', '19:00:00'),
      publishedAt: kst('2026-12-09', '20:10:00'),
      blocks: [
        h2('b01', '함수는 왜 쓸까?'),
        p('b02', '같은 코드를 여러 번 복사해서 쓰면, 고칠 일이 생겼을 때 모든 곳을 찾아 고쳐야 합니다. 함수는 자주 쓰는 코드에 이름을 붙여 두고 필요할 때 불러 쓰는 방법입니다.'),
        quote('b03', '같은 코드를 세 번 썼다면, 함수로 만들 때가 된 것이다.'),
        h2('b04', '함수 정의하고 호출하기'),
        p('b05', 'def 뒤에 함수 이름과 괄호를 쓰고, 콜론 다음 줄부터 들여써서 할 일을 적습니다. 정의만으로는 실행되지 않고, 이름 뒤에 괄호를 붙여 호출해야 실행됩니다.'),
        code('b06', 'def greet(name):\n    print(name + "님, 안녕하세요!")\n\ngreet("서연")   # 서연님, 안녕하세요!\ngreet("도윤")   # 도윤님, 안녕하세요!'),
        h2('b07', '매개변수와 반환값'),
        p('b08', '괄호 안의 name처럼 함수가 받는 값을 매개변수라고 합니다. return은 함수가 계산한 결과를 호출한 곳으로 돌려줍니다. return을 만나면 함수는 그 자리에서 끝납니다.'),
        code('b09', 'def average(a, b, c):\n    total = a + b + c\n    return total / 3\n\nresult = average(80, 90, 100)\nprint(result)   # 90.0'),
        callout('b10', 'print는 화면에 보여주기만 하고, return은 값을 돌려줍니다. 결과를 변수에 담아 다시 쓰려면 return이 필요해요.'),
        quickCheck('b11', 'quiz-w4', 'q1'),
        h2('b12', '기본값이 있는 매개변수'),
        p('b13', '매개변수에 기본값을 정해 두면, 호출할 때 그 값을 생략할 수 있습니다. 기본값이 있는 매개변수는 항상 뒤쪽에 적습니다.'),
        code('b14', 'def power(base, exponent=2):\n    return base ** exponent\n\nprint(power(5))       # 25\nprint(power(2, 10))   # 1024'),
      ],
    },
    {
      id: 'note-w5',
      week: 5,
      title: '딕셔너리',
      summary: '키로 값을 찾는 자료형, 딕셔너리의 기본 사용법.',
      status: 'draft',
      createdAt: kst('2026-12-11', '21:00:00'),
      updatedAt: kst('2026-12-12', '10:20:00'),
      publishedAt: null,
      blocks: [
        h2('b01', '키와 값'),
        p('b02', '딕셔너리는 키와 값을 한 쌍으로 저장합니다. 리스트가 순서(번호)로 값을 찾는다면, 딕셔너리는 이름(키)으로 값을 찾습니다.'),
        code('b03', 'scores = {"서연": 95, "도윤": 88}\nprint(scores["서연"])   # 95'),
        p('b04', '(작성 중) get(), keys(), values() 예제 추가하기'),
      ],
    },
  ],
  quizzes: [
    {
      id: 'quiz-w1',
      title: '1주차 변수 퀴즈',
      description: '변수와 자료형 노트를 읽고 풀어보세요.',
      status: 'published',
      createdAt: kst('2026-11-30', '19:30:00'),
      publishedAt: kst('2026-11-30', '20:05:00'),
      dueAt: kst('2026-12-09', '23:59:59'),
      questions: [
        {
          id: 'q1',
          prompt: '다음 중 변수 이름으로 사용할 수 없는 것은?',
          options: ['user_name', '2nd_score', 'total2', '_count'],
          correct: 1,
          explanation: '변수 이름은 숫자로 시작할 수 없습니다. `2nd_score`는 숫자 2로 시작해서 오류가 납니다. 밑줄(`_`)로 시작하는 것은 가능합니다.',
          note: 'note-w1',
          block: 'b04',
        },
        {
          id: 'q2',
          prompt: 'type(3.14)의 결과는?',
          options: ["<class 'int'>", "<class 'float'>", "<class 'str'>", "<class 'bool'>"],
          correct: 1,
          explanation: '소수점이 있는 숫자는 `float`입니다. 정수는 `int`, 따옴표로 감싼 값은 `str`입니다.',
          note: 'note-w1',
          block: 'b07',
        },
        {
          id: 'q3',
          prompt: 'a = "3", b = "4"일 때 print(a + b)의 출력 결과는?',
          options: ['7', '34', '12', '오류가 난다'],
          correct: 1,
          explanation: '따옴표로 감싼 `"3"`과 `"4"`는 숫자가 아니라 문자열입니다. 문자열끼리 `+`를 하면 이어 붙여져서 `34`가 됩니다.\n\n```python\nprint(int(a) + int(b))  # 7\n```',
          note: 'note-w1',
          block: 'b09',
        },
      ],
    },
    {
      id: 'quiz-w2',
      title: '2주차 조건문 퀴즈',
      description: 'if, elif, else와 비교 연산자를 확인해요.',
      status: 'published',
      createdAt: kst('2026-12-02', '20:30:00'),
      publishedAt: kst('2026-12-02', '21:05:00'),
      dueAt: kst('2026-12-11', '23:59:59'),
      questions: [
        {
          id: 'q1',
          prompt: 'score = 85일 때, 90 이상이면 A, 80 이상이면 B, 나머지는 C를 출력하는 if-elif-else 문의 결과는?',
          options: ['A', 'B', 'C', '아무것도 출력되지 않는다'],
          correct: 1,
          explanation: '`85 >= 90`은 거짓이라 넘어가고, 다음 조건 `85 >= 80`이 참이므로 B가 출력됩니다. 조건은 위에서부터 검사하고 처음 참인 곳만 실행합니다.',
          note: 'note-w2',
          block: 'b04',
        },
        {
          id: 'q2',
          prompt: '두 값이 같은지 비교할 때 쓰는 연산자는?',
          options: ['=', '==', '!=', '=>'],
          correct: 1,
          explanation: '`=`는 값을 넣는 기호이고, `==`가 같은지 비교하는 기호입니다.',
          note: 'note-w2',
          block: 'b08',
        },
        {
          id: 'q3',
          prompt: 'x = 7일 때 x > 5 and x < 10의 값은?',
          options: ['True', 'False', '7', '오류가 난다'],
          correct: 0,
          explanation: '`7 > 5`도 참, `7 < 10`도 참입니다. `and`는 두 조건이 모두 참일 때 `True`가 됩니다.',
          note: 'note-w2',
          block: 'b06',
        },
      ],
    },
    {
      id: 'quiz-w3',
      title: '3주차 반복문 퀴즈',
      description: 'for, while, range()를 확인하는 4문제예요.',
      status: 'published',
      createdAt: kst('2026-12-05', '16:00:00'),
      publishedAt: kst('2026-12-05', '16:35:00'),
      dueAt: kst('2026-12-14', '23:59:59'),
      questions: [
        {
          id: 'q1',
          prompt: 'for i in range(3): print(i)의 출력으로 알맞은 것은?',
          options: ['1 2 3', '0 1 2', '0 1 2 3', '3'],
          correct: 1,
          explanation: '`range(3)`은 0부터 시작해 3 직전까지, 즉 0, 1, 2를 만듭니다.',
          note: 'note-w3',
          block: 'b02',
        },
        {
          id: 'q2',
          prompt: 'range(1, 6)이 만드는 숫자는?',
          options: ['1부터 6까지', '1부터 5까지', '0부터 6까지', '0부터 5까지'],
          correct: 1,
          explanation: '`range(시작, 끝)`에서 끝 숫자는 포함되지 않습니다. `range(1, 6)`은 1, 2, 3, 4, 5입니다.',
          note: 'note-w3',
          block: 'b04',
        },
        {
          id: 'q3',
          prompt: '반복문을 즉시 끝내고 빠져나오는 키워드는?',
          options: ['continue', 'pass', 'break', 'return'],
          correct: 2,
          explanation: '`break`는 반복을 즉시 끝냅니다. `continue`는 이번 차례만 건너뛰고 다음 반복으로 넘어갑니다.',
          note: 'note-w3',
          block: 'b10',
        },
        {
          id: 'q4',
          prompt: 'while count > 0: 안에서 count -= 1을 빼먹으면 어떻게 될까?',
          options: ['3번 반복하고 끝난다', '한 번도 실행되지 않는다', '끝나지 않고 계속 반복한다', '오류가 나서 멈춘다'],
          correct: 2,
          explanation: '조건 `count > 0`이 계속 참이라 반복이 끝나지 않습니다. 이것을 무한 반복이라고 합니다.\n\n```python\ncount = 3\nwhile count > 0:\n    print(count)\n    count -= 1  # 이 줄이 꼭 필요해요\n```',
          note: 'note-w3',
          block: 'b07',
        },
      ],
    },
    {
      id: 'quiz-w4',
      title: '4주차 함수 퀴즈',
      description: '함수 정의, 매개변수, 반환값을 확인해요.',
      status: 'published',
      createdAt: kst('2026-12-09', '19:40:00'),
      publishedAt: kst('2026-12-09', '20:15:00'),
      dueAt: kst('2026-12-21', '23:59:59'),
      questions: [
        {
          id: 'q1',
          prompt: 'def show(n): print(n * 2)일 때, x = show(5)를 실행한 뒤 x의 값은?',
          options: ['10', '5', 'None', '오류가 난다'],
          correct: 2,
          explanation: '`show`는 `print`로 10을 화면에 보여주기만 하고 `return`이 없습니다. 돌려주는 값이 없는 함수의 결과는 `None`입니다.\n\n```python\ndef show(n):\n    return n * 2  # 이렇게 바꾸면 x는 10\n```',
          note: 'note-w4',
          block: 'b10',
        },
        {
          id: 'q2',
          prompt: '파이썬에서 함수를 정의할 때 쓰는 키워드는?',
          options: ['func', 'def', 'function', 'define'],
          correct: 1,
          explanation: '파이썬에서는 `def` 키워드로 함수를 정의합니다.',
          note: 'note-w4',
          block: 'b05',
        },
        {
          id: 'q3',
          prompt: 'def power(base, exponent=2): return base ** exponent일 때 power(5)의 결과는?',
          options: ['5', '10', '25', '오류가 난다'],
          correct: 2,
          explanation: '`exponent`를 생략하면 기본값 2가 쓰입니다. `5 ** 2`는 25입니다.',
          note: 'note-w4',
          block: 'b13',
        },
      ],
    },
    {
      id: 'quiz-w5',
      title: '5주차 딕셔너리 퀴즈',
      description: '',
      status: 'draft',
      createdAt: kst('2026-12-12', '10:30:00'),
      publishedAt: null,
      dueAt: null,
      questions: [
        {
          id: 'q1',
          prompt: 'scores = {"서연": 95, "도윤": 88}에서 95를 꺼내는 코드는?',
          options: ['scores[0]', 'scores["서연"]', 'scores.서연', 'scores("서연")'],
          correct: 1,
          explanation: '딕셔너리는 순서가 아니라 키로 값을 찾습니다.',
          note: null,
          block: null,
        },
        {
          id: 'q2',
          prompt: '딕셔너리에 없는 키를 대괄호로 꺼내면?',
          options: ['None이 나온다', '0이 나온다', 'KeyError가 난다', '빈 문자열이 나온다'],
          correct: 2,
          explanation: '없는 키를 `[]`로 꺼내면 `KeyError`가 납니다. `get()`을 쓰면 `None`을 돌려줍니다.',
          note: null,
          block: null,
        },
      ],
    },
  ],
  events: [
    { id: 'ev-1205', title: '2주차 스터디 모임', memo: '온라인(Zoom) · 조건문 실습 문제 풀이', startAt: kst('2026-12-05', '14:00:00'), allDay: false },
    { id: 'ev-1212', title: '3주차 스터디 모임', memo: '온라인(Zoom) · 반복문 실습 문제 풀이', startAt: kst('2026-12-12', '14:00:00'), allDay: false },
    { id: 'ev-1219', title: '중간 점검 테스트', memo: '1~4주차 범위, 객관식 20문제', startAt: kst('2026-12-19'), allDay: true },
    { id: 'ev-1223', title: '질문 답변 라이브', memo: '함수와 딕셔너리 질문을 미리 정리해 오세요', startAt: kst('2026-12-23', '20:00:00'), allDay: false },
    { id: 'ev-1226', title: '4주차 스터디 모임', memo: '온라인(Zoom) · 함수 실습 문제 풀이', startAt: kst('2026-12-26', '14:00:00'), allDay: false },
    { id: 'ev-0102', title: '5주차 스터디 모임', memo: '', startAt: kst('2027-01-02', '14:00:00'), allDay: false },
  ],
};

const toeic = {
  id: 'demo-toeic',
  tutor: 'taeho',
  title: '토익 800 스터디',
  category: '어학',
  description: '주 2회, Part 5 문법과 LC를 번갈아 다루는 800점 목표 스터디예요.',
  inviteCode: 'STUDY-TQ8N4R',
  createdAt: kst('2026-11-19', '09:30:00'),
  members: [{ who: 'seoyeon', joinedAt: kst('2026-11-27', '12:20:00') }],
  notes: [
    {
      id: 'note-t1',
      week: 1,
      title: 'Part 5 · 품사 자리 찾기',
      summary: '빈칸 앞뒤만 보고 품사를 고르는 세 가지 규칙.',
      status: 'published',
      createdAt: kst('2026-11-26', '10:00:00'),
      publishedAt: kst('2026-11-26', '18:00:00'),
      blocks: [
        h2('b01', '빈칸 앞뒤를 먼저 본다'),
        p('b02', 'Part 5 문제의 약 30%는 품사 문제입니다. 해석하기 전에 빈칸 앞뒤 단어의 품사를 확인하면 10초 안에 풀 수 있습니다.'),
        callout('b03', '관사(a, the)와 전치사 사이는 명사, be동사 뒤는 형용사, 동사 앞뒤는 부사 자리입니다.'),
        quote('b04', 'The manager spoke ------- about the new policy. → 동사 spoke 뒤는 부사 자리이므로 enthusiastically'),
        p('b05', '보기에서 -tion, -ment, -ness로 끝나는 단어는 명사, -ly로 끝나는 단어는 대부분 부사입니다.'),
      ],
    },
    {
      id: 'note-t2',
      week: 2,
      title: 'LC Part 2 · 의문사 의문문',
      summary: '첫 단어만 잘 들어도 절반은 맞히는 Part 2 요령.',
      status: 'published',
      createdAt: kst('2026-12-03', '10:00:00'),
      publishedAt: kst('2026-12-03', '18:30:00'),
      blocks: [
        h2('b01', '첫 단어가 정답을 정한다'),
        p('b02', 'Who, When, Where, Why, How로 시작하는 질문에는 Yes나 No로 답할 수 없습니다. 보기가 Yes나 No로 시작하면 바로 지웁니다.'),
        callout('b03', 'When은 시간 표현, Where는 장소, Who는 사람 이름이나 직책이 정답입니다.'),
        p('b04', '질문에 나온 단어와 발음이 비슷한 단어가 들리는 보기는 함정인 경우가 많습니다.'),
      ],
    },
  ],
  quizzes: [
    {
      id: 'quiz-t1',
      title: 'Part 5 품사 퀴즈',
      description: '빈칸에 알맞은 품사를 골라보세요.',
      status: 'published',
      createdAt: kst('2026-12-04', '09:00:00'),
      publishedAt: kst('2026-12-04', '09:20:00'),
      dueAt: kst('2026-12-17', '23:59:59'),
      questions: [
        {
          id: 'q1',
          prompt: 'The company announced a ------- in ticket prices.',
          options: ['reduce', 'reduction', 'reductive', 'reduced'],
          correct: 1,
          explanation: '관사 `a` 뒤, 전치사 `in` 앞은 명사 자리입니다. `reduction`이 명사입니다.',
          note: 'note-t1',
          block: 'b03',
        },
        {
          id: 'q2',
          prompt: "Ms. Park responded ------- to the customer's complaint.",
          options: ['quick', 'quickly', 'quickness', 'quicken'],
          correct: 1,
          explanation: '동사 `responded`를 꾸미는 부사 자리입니다.',
          note: 'note-t1',
          block: 'b03',
        },
        {
          id: 'q3',
          prompt: 'The new software is very -------.',
          options: ['rely', 'reliably', 'reliable', 'reliability'],
          correct: 2,
          explanation: 'be동사와 `very` 뒤는 형용사 자리입니다.',
          note: 'note-t1',
          block: 'b03',
        },
      ],
    },
  ],
  events: [
    { id: 'ev-t1', title: 'LC 모의고사 풀이', memo: 'Part 2 30문제, 끝나고 오답 정리', startAt: kst('2026-12-15', '19:30:00'), allDay: false },
    { id: 'ev-t2', title: '단어 시험 (Day 11~15)', memo: '', startAt: kst('2026-12-22'), allDay: true },
  ],
};

const engineer = {
  id: 'demo-engineer',
  tutor: 'taeho',
  title: '정보처리기사 필기반',
  category: '자격증·시험',
  description: '2027년 1회 필기 대비. 과목별 핵심 요약과 기출 풀이를 함께해요.',
  inviteCode: 'STUDY-EX3H9C',
  createdAt: kst('2026-12-01', '13:00:00'),
  members: [],
  notes: [
    {
      id: 'note-e1',
      week: 1,
      title: '1과목 · 요구사항 분석',
      summary: '요구사항의 종류와 개발 단계를 정리했어요.',
      status: 'published',
      createdAt: kst('2026-12-02', '11:00:00'),
      publishedAt: kst('2026-12-02', '15:00:00'),
      blocks: [
        h2('b01', '기능 요구사항과 비기능 요구사항'),
        p('b02', '기능 요구사항은 시스템이 무엇을 해야 하는지, 비기능 요구사항은 얼마나 잘 해야 하는지(성능, 보안, 사용성)를 말합니다.'),
        callout('b03', '시험 단골: "응답 시간 3초 이내"는 비기능 요구사항입니다.'),
        h2('b04', '요구사항 개발 4단계'),
        p('b05', '도출, 분석, 명세, 확인 순서입니다. 앞 글자를 따서 "도분명확"으로 외웁니다.'),
      ],
    },
  ],
  quizzes: [],
  events: [],
};

export const classes = [python, toeic, engineer];

/** Finished quizzes and Quick Checks. `picks` is the chosen option per question. */
export const attempts = [
  // 박서연: three of four quizzes done, with a few misses that feed the review list.
  { id: 'demo-qc-w1', who: 'seoyeon', classId: 'demo-python', quizId: 'quiz-w1', noteId: 'note-w1', startedAt: kst('2026-11-30', '21:02:00'), completedAt: kst('2026-11-30', '21:03:00'), picks: { q1: 1 } },
  { id: 'demo-quiz-w1', who: 'seoyeon', classId: 'demo-python', quizId: 'quiz-w1', noteId: null, startedAt: kst('2026-12-01', '20:25:00'), completedAt: kst('2026-12-01', '20:32:00'), picks: { q1: 1, q2: 1, q3: 0 } },
  { id: 'demo-quiz-w2', who: 'seoyeon', classId: 'demo-python', quizId: 'quiz-w2', noteId: null, startedAt: kst('2026-12-03', '21:09:00'), completedAt: kst('2026-12-03', '21:15:00'), picks: { q1: 0, q2: 1, q3: 0 } },
  { id: 'demo-quiz-w3', who: 'seoyeon', classId: 'demo-python', quizId: 'quiz-w3', noteId: null, startedAt: kst('2026-12-06', '15:15:00'), completedAt: kst('2026-12-06', '15:24:00'), picks: { q1: 1, q2: 0, q3: 2, q4: 3 } },
  { id: 'demo-qc-w4', who: 'seoyeon', classId: 'demo-python', quizId: 'quiz-w4', noteId: 'note-w4', startedAt: kst('2026-12-10', '21:47:00'), completedAt: kst('2026-12-10', '21:48:00'), picks: { q1: 0 } },
  // 이도윤: one quiz only.
  { id: 'demo-qc-w1', who: 'doyun', classId: 'demo-python', quizId: 'quiz-w1', noteId: 'note-w1', startedAt: kst('2026-12-02', '07:50:00'), completedAt: kst('2026-12-02', '07:51:00'), picks: { q1: 1 } },
  { id: 'demo-quiz-w1', who: 'doyun', classId: 'demo-python', quizId: 'quiz-w1', noteId: null, startedAt: kst('2026-12-02', '08:00:00'), completedAt: kst('2026-12-02', '08:06:00'), picks: { q1: 1, q2: 1, q3: 1 } },
];

/**
 * 박서연's review items. `key` names the FSRS history in fsrs_cards.json,
 * which was computed with the app's own ReviewItem + fsrs package.
 */
export const reviews = [
  { who: 'seoyeon', key: 'w1-q3', classId: 'demo-python', quizId: 'quiz-w1', questionId: 'q3', picked: 0 },
  { who: 'seoyeon', key: 'w2-q1', classId: 'demo-python', quizId: 'quiz-w2', questionId: 'q1', picked: 0 },
  { who: 'seoyeon', key: 'w3-q2', classId: 'demo-python', quizId: 'quiz-w3', questionId: 'q2', picked: 0 },
  { who: 'seoyeon', key: 'w3-q4', classId: 'demo-python', quizId: 'quiz-w3', questionId: 'q4', picked: 3 },
  { who: 'seoyeon', key: 'w4-q1', classId: 'demo-python', quizId: 'quiz-w4', questionId: 'q1', picked: 0 },
];

/** 박서연's highlights, memos and bookmark; they also show up in the PDF. */
export const annotations = [
  { id: 'demo-hl-w4-b08', who: 'seoyeon', classId: 'demo-python', noteId: 'note-w4', blockId: 'b08', type: 'highlight', at: kst('2026-12-10', '21:35:00') },
  { id: 'demo-memo-w4-b05', who: 'seoyeon', classId: 'demo-python', noteId: 'note-w4', blockId: 'b05', type: 'memo', content: 'greet만 쓰면 아무 일도 안 일어남. greet()처럼 괄호까지 써야 실행!', selectedText: '정의만으로는 실행되지 않고, 이름 뒤에 괄호를 붙여 호출해야 실행됩니다.', at: kst('2026-12-10', '21:38:00') },
  { id: 'demo-memo-w4-b08', who: 'seoyeon', classId: 'demo-python', noteId: 'note-w4', blockId: 'b08', type: 'memo', content: '시험에 나올 듯. print랑 return 차이 다시 보기', selectedText: 'return은 함수가 계산한 결과를 호출한 곳으로 돌려줍니다.', at: kst('2026-12-10', '21:42:00') },
  { id: 'demo-bm-w4', who: 'seoyeon', classId: 'demo-python', noteId: 'note-w4', blockId: null, type: 'bookmark', at: kst('2026-12-10', '21:44:00') },
  { id: 'demo-hl-w3-b07', who: 'seoyeon', classId: 'demo-python', noteId: 'note-w3', blockId: 'b07', type: 'highlight', at: kst('2026-12-06', '15:05:00') },
  { id: 'demo-memo-w3-b07', who: 'seoyeon', classId: 'demo-python', noteId: 'note-w3', blockId: 'b07', type: 'memo', content: 'count -= 1 빼먹어서 무한 반복 났었음', selectedText: '반복 안에서 조건을 바꿔 주지 않으면 끝나지 않는 무한 반복이 됩니다.', at: kst('2026-12-06', '15:08:00') },
];

/** The lecture video of the Python class; the file itself lives on the backend. */
export const video = {
  classId: 'demo-python',
  title: '4주차 함수 핵심 정리',
  description: '함수 정의, 매개변수, 반환값을 짧게 복습하는 요약 강의예요. 노트를 읽은 뒤에 보면 좋아요.',
  createdAt: kst('2026-12-10', '09:30:00'),
};
