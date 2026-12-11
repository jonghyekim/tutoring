import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_exercise.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_expression.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_framing.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_gesture.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_mood.dart';
import 'package:tutoring/features/mascot/domain/mascot_model.dart';
import 'package:tutoring/features/mascot/presentation/controllers/mascot_morph_groups.dart';

void main() {
  group('MascotExpression', () {
    test('keys are unique and round-trip through fromKey', () {
      final keys = MascotExpression.values.map((e) => e.key).toSet();
      expect(keys, hasLength(MascotExpression.values.length));
      for (final expression in MascotExpression.values) {
        expect(MascotExpression.fromKey(expression.key), expression);
      }
      expect(MascotExpression.fromKey('lookLeft'), isNull);
    });

    test('every expression belongs to exactly one group', () {
      final grouped = [
        for (final group in MascotExpressionGroup.values)
          ...MascotExpression.inGroup(group),
      ];
      expect(grouped, unorderedEquals(MascotExpression.values));
    });
  });

  group('MascotMood', () {
    test('the neutral mood leaves the face at rest', () {
      expect(MascotMood.neutral.face, isEmpty);
      expect(MascotMood.neutral.valueOf(MascotExpression.happy), 0);
    });

    test('every other mood moves the face with values between 0 and 1', () {
      for (final mood in MascotMood.values) {
        if (mood == MascotMood.neutral) continue;
        expect(mood.face, isNotEmpty, reason: mood.name);
        for (final value in mood.face.values) {
          expect(value, inInclusiveRange(0.01, 1), reason: mood.name);
        }
      }
    });

    test('a yawn opens the mouth and closes the eyes', () {
      expect(MascotMood.yawn.valueOf(MascotExpression.aa), 1);
      expect(MascotMood.yawn.valueOf(MascotExpression.blink), 1);
      expect(MascotMood.yawn.valueOf(MascotExpression.happy), 0);
    });
  });

  group('MascotExercise', () {
    test('keys and names are unique, and each is done at least twice', () {
      final keys = MascotExercise.values.map((e) => e.key).toSet();
      final labels = MascotExercise.values.map((e) => e.label).toSet();
      expect(keys, hasLength(MascotExercise.values.length));
      expect(labels, hasLength(MascotExercise.values.length));
      for (final exercise in MascotExercise.values) {
        expect(exercise.reps, greaterThanOrEqualTo(2), reason: exercise.name);
        expect(exercise.amount, isNotEmpty, reason: exercise.name);
      }
    });
  });

  group('morph groups', () {
    test('names are sorted by face part and get a short label', () {
      expect(mascotMorphGroupOf('browDownLeft'), MascotMorphGroup.brow);
      expect(mascotMorphLabel('browDownLeft'), '왼쪽 내리기');
      expect(mascotMorphGroupOf('eyeBlinkLeft'), MascotMorphGroup.eye);
      expect(mascotMorphLabel('eyeBlinkLeft'), '왼쪽 감기');
      expect(mascotMorphGroupOf('cheekPuff'), MascotMorphGroup.cheek);
      expect(mascotMorphLabel('cheekPuff'), '양쪽 부풀리기');
      expect(mascotMorphGroupOf('jawOpen'), MascotMorphGroup.jaw);
      expect(mascotMorphGroupOf('tongueOut'), MascotMorphGroup.tongue);
      expect(mascotMorphGroupOf('faceSquash'), MascotMorphGroup.whole);
    });

    test('a known part with an unknown movement keeps its own name', () {
      expect(mascotMorphGroupOf('mouthDimpleLeft'), MascotMorphGroup.mouth);
      expect(mascotMorphLabel('mouthDimpleLeft'), 'mouthDimpleLeft');
    });

    test('other names go to "other" unchanged', () {
      expect(mascotMorphGroupOf('Fcl_BRW_Angry'), MascotMorphGroup.other);
      expect(mascotMorphLabel('Fcl_BRW_Angry'), 'Fcl_BRW_Angry');
      // A part's name must be a whole word of the morph's name.
      expect(mascotMorphGroupOf('eyelashCurl'), MascotMorphGroup.other);
      expect(mascotMorphGroupOf('eye'), MascotMorphGroup.other);
    });

    test('grouping keeps the given order and drops empty groups', () {
      final grouped = groupMascotMorphs([
        'mouthPucker',
        'browInnerUp',
        'whiskerTwitch',
        'mouthFunnel',
      ]);
      expect(grouped.keys, [
        MascotMorphGroup.brow,
        MascotMorphGroup.mouth,
        MascotMorphGroup.other,
      ]);
      expect(grouped[MascotMorphGroup.mouth], ['mouthPucker', 'mouthFunnel']);
    });
  });

  // The Dart side and the files under web/ are separate worlds: nothing
  // but these checks notices when one is renamed without the other.
  group('web files', () {
    final script = File('web/${MascotModel.scriptPath}');
    final hamster = File('web/mascot/hamster.js');
    final exercises = File('web/mascot/exercises.js');

    test('the script and the hamster it draws exist under web/', () {
      expect(script.existsSync(), isTrue);
      expect(hamster.existsSync(), isTrue);
      expect(script.readAsStringSync(), contains("from './hamster.js'"));
    });

    test('the hamster has every expression by its key', () {
      final source = hamster.readAsStringSync();
      for (final expression in MascotExpression.values) {
        expect(
          source,
          contains(RegExp('^  ${expression.key}: \\{', multiLine: true)),
          reason: 'EXPRESSIONS.${expression.key}',
        );
      }
    });

    test('every fine control of the hamster has a group and a label', () {
      final list = RegExp(
        r'export const MORPH_NAMES = \[(.*?)\];',
        dotAll: true,
      ).firstMatch(hamster.readAsStringSync());
      expect(list, isNotNull);
      final names = [
        for (final match in RegExp(r"'(\w+)'").allMatches(list!.group(1)!))
          match.group(1)!,
      ];
      expect(names, hasLength(36));
      expect(names.toSet(), hasLength(names.length));
      for (final name in names) {
        expect(
          mascotMorphGroupOf(name),
          isNot(MascotMorphGroup.other),
          reason: name,
        );
        expect(mascotMorphLabel(name), isNot(name), reason: name);
      }
    });

    test('mascot.js knows every gesture and framing by its key', () {
      final source = script.readAsStringSync();
      for (final gesture in MascotGesture.values) {
        expect(
          source,
          contains(RegExp('^  ${gesture.key}: \\{', multiLine: true)),
          reason: 'GESTURES.${gesture.key}',
        );
      }
      for (final framing in MascotFraming.values) {
        expect(source, contains("'${framing.key}'"), reason: framing.key);
      }
    });

    test('exercises.js has every exercise, done as often as Dart says', () {
      expect(exercises.existsSync(), isTrue);
      expect(script.readAsStringSync(), contains("from './exercises.js'"));
      // `  jumpingJacks: {` followed by `    reps: 10,`.
      final found = {
        for (final match in RegExp(
          r'^  (\w+): \{\n    reps: (\d+),$',
          multiLine: true,
        ).allMatches(exercises.readAsStringSync()))
          match.group(1)!: int.parse(match.group(2)!),
      };
      expect(found, {
        for (final exercise in MascotExercise.values)
          exercise.key: exercise.reps,
      });
    });

    test('every face control and joint an exercise moves exists', () {
      final source = exercises.readAsStringSync();
      final hamsterSource = hamster.readAsStringSync();
      final morphs = RegExp(
        r"body\.morph\(\s*[`']([A-Za-z]+)(\$\{side\})?[`']",
      ).allMatches(source);
      expect(morphs, isNotEmpty);
      for (final match in morphs) {
        final names =
            match.group(2) == null
                ? [match.group(1)!]
                : ['${match.group(1)}Left', '${match.group(1)}Right'];
        for (final name in names) {
          expect(hamsterSource, contains("  '$name',"), reason: name);
        }
      }
      final joints = RegExp(
        r"body\.(?:add|aim|shift)\(\s*'(\w+)'",
      ).allMatches(source);
      expect(joints, isNotEmpty);
      for (final match in joints) {
        final name = match.group(1)!;
        // Arms, shoulders and feet are made in a loop over both sides.
        final base = name.replaceFirst(RegExp('^(left|right)'), '');
        expect(
          hamsterSource.contains("_joint('$name'") ||
              hamsterSource.contains('}$base`') ||
              hamsterSource.contains("'left$base'"),
          isTrue,
          reason: name,
        );
      }
    });

    test('the hamster says what each framing shows', () {
      final source = hamster.readAsStringSync();
      for (final framing in MascotFraming.values) {
        expect(
          source,
          contains(RegExp('^ +${framing.key}: \\{ top: ', multiLine: true)),
          reason: 'frames.${framing.key}',
        );
      }
    });

    test('index.html maps the open-source module to a file that exists', () {
      final html = File('web/index.html').readAsStringSync();
      final importMap = RegExp(
        r'<script type="importmap">(.*?)</script>',
        dotAll: true,
      ).firstMatch(html);
      expect(importMap, isNotNull);
      final targets = RegExp(
        r'"\./(mascot/vendor/[^"]+)"',
      ).allMatches(importMap!.group(1)!).map((match) => match.group(1)!);
      expect(targets, hasLength(1));
      for (final target in targets) {
        final exists =
            target.endsWith('/')
                ? Directory('web/$target').existsSync()
                : File('web/$target').existsSync();
        expect(exists, isTrue, reason: target);
      }
    });

    test('the open-source license travels with the code', () {
      expect(File('web/mascot/vendor/three/LICENSE').existsSync(), isTrue);
    });
  });
}
