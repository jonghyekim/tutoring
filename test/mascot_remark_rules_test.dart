import 'package:flutter_test/flutter_test.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_moment.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_speech.dart';
import 'package:tutoring/features/mascot/domain/remark_rules.dart';

const _lines = [
  MascotSpeech.remark('test.1', '하나'),
  MascotSpeech.remark('test.2', '둘'),
  MascotSpeech.remark('test.3', '셋'),
];

void main() {
  final start = DateTime(2026, 12, 7, 14);
  DateTime after({int minutes = 0, int seconds = 0}) =>
      start.add(Duration(minutes: minutes, seconds: seconds));

  group('how often', () {
    test('anything may be said when nothing was said yet', () {
      final book = RemarkBook();
      for (final moment in MascotMoment.values) {
        expect(book.allows(moment, start), isTrue, reason: moment.name);
      }
    });

    test('a remark on what the learner did waits 10 seconds after the last '
        'bubble', () {
      final book = RemarkBook()..bubbleClosed(start);
      expect(book.allows(MascotMoment.quizStart, after(seconds: 9)), isFalse);
      expect(book.allows(MascotMoment.quizStart, after(seconds: 10)), isTrue);
    });

    test('a remark nobody asked for waits a minute', () {
      final book = RemarkBook()..bubbleClosed(start);
      for (final moment in [
        MascotMoment.idle,
        MascotMoment.deadline,
        MascotMoment.homeReturn,
      ]) {
        expect(book.allows(moment, after(seconds: 59)), isFalse);
        expect(book.allows(moment, after(minutes: 1)), isTrue);
      }
    });

    test('a moment rests before it is remarked on again', () {
      final book = RemarkBook()
        ..said(MascotMoment.noteOpened, _lines.first, start);
      expect(book.allows(MascotMoment.noteOpened, after(minutes: 9)), isFalse);
      expect(book.allows(MascotMoment.noteOpened, after(minutes: 10)), isTrue);
      // Another moment has its own rest.
      expect(book.allows(MascotMoment.videoOpened, after(minutes: 1)), isTrue);
    });

    test('starting a quiz is cheered every time', () {
      final book = RemarkBook()
        ..said(MascotMoment.quizStart, _lines.first, start)
        ..bubbleClosed(after(seconds: 5));
      expect(book.allows(MascotMoment.quizStart, after(seconds: 15)), isTrue);
    });

    test('a once-a-visit moment is not remarked on again until reset', () {
      final book = RemarkBook()
        ..said(MascotMoment.deadline, _lines.first, start);
      expect(book.allows(MascotMoment.deadline, after(minutes: 600)), isFalse);
      book.reset();
      expect(book.allows(MascotMoment.deadline, after(minutes: 600)), isTrue);
    });

    test('a clock that went backwards does not silence the mascot', () {
      final book = RemarkBook()
        ..bubbleClosed(start)
        ..said(MascotMoment.noteOpened, _lines.first, start);
      final earlier = start.subtract(const Duration(hours: 1));
      expect(book.allows(MascotMoment.noteOpened, earlier), isTrue);
    });
  });

  group('which line', () {
    test('the roll picks among the lines', () {
      final book = RemarkBook();
      expect(book.pick(MascotMoment.idle, _lines, (_) => 0).id, 'test.1');
      expect(book.pick(MascotMoment.idle, _lines, (_) => 2).id, 'test.3');
    });

    test('the line said last is left out', () {
      final book = RemarkBook();
      var counts = <int>[];
      int roll(int count) {
        counts.add(count);
        return 0;
      }

      final first = book.pick(MascotMoment.idle, _lines, roll);
      book.said(MascotMoment.idle, first, start);
      final second = book.pick(MascotMoment.idle, _lines, roll);
      book.said(MascotMoment.idle, second, start);
      final third = book.pick(MascotMoment.idle, _lines, roll);

      expect([first.id, second.id, third.id], ['test.1', 'test.2', 'test.1']);
      expect(counts, [3, 2, 2]);
    });

    test('never the same line twice in a row, whatever the roll', () {
      final book = RemarkBook();
      String? last;
      for (var turn = 0; turn < 50; turn++) {
        final line = book.pick(MascotMoment.idle, _lines, (n) => turn % n);
        expect(line.id, isNot(last));
        book.said(MascotMoment.idle, line, start);
        last = line.id;
      }
    });

    test('each moment remembers its own last line', () {
      final book = RemarkBook()
        ..said(MascotMoment.idle, _lines.first, start);
      expect(book.pick(MascotMoment.welcome, _lines, (_) => 0).id, 'test.1');
    });

    test('a single line is said again', () {
      final book = RemarkBook()
        ..said(MascotMoment.idle, _lines.first, start);
      final only = [_lines.first];
      expect(book.pick(MascotMoment.idle, only, (_) => 0).id, 'test.1');
    });

    test('a roll out of range still gives a line', () {
      final book = RemarkBook();
      expect(book.pick(MascotMoment.idle, _lines, (_) => 99).id, 'test.3');
      expect(book.pick(MascotMoment.idle, _lines, (_) => -1).id, 'test.1');
    });
  });
}
