import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tutoring/features/mascot/domain/mascot_model.dart';
import 'package:tutoring/features/mascot/presentation/services/mascot_engine_webview.dart';

/// The mobile apps draw the mascot from `assets/mascot/`: a page and one
/// script that `tool/build_mascot_bundle.mjs` builds from `web/mascot/`.
/// These tests keep the three in step: the built script with its sources,
/// the page with the script, and the Dart engine with the page.
void main() {
  const bundlePath = 'assets/mascot/mascot.bundle.js';
  const rebuild = 'node tool/build_mascot_bundle.mjs';

  /// The same fingerprint the build script writes: FNV-1a over the bytes,
  /// skipping CR so the kind of line break does not matter.
  String fingerprint(List<int> bytes) {
    var hash = 0x811c9dc5;
    for (final byte in bytes) {
      if (byte == 13) continue;
      hash = ((hash ^ byte) * 0x01000193) & 0xFFFFFFFF;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }

  /// The sources the bundle was built from, with their fingerprints at
  /// that time, as its first line says.
  Map<String, String> builtFrom() {
    final firstLine =
        File(bundlePath).readAsStringSync().split('\n').first.trim();
    final match = RegExp(
      r'^/\* mascot-bundle (\{.*\}) \*/$',
    ).firstMatch(firstLine);
    expect(match, isNotNull, reason: '$bundlePath has no source list');
    return (jsonDecode(match!.group(1)!) as Map<String, dynamic>)
        .cast<String, String>();
  }

  test('the bundle is built from the mascot files of the web', () {
    expect(
      builtFrom().keys,
      containsAll([
        'web/mascot/mascot.js',
        'web/mascot/hamster.js',
        'web/mascot/exercises.js',
      ]),
    );
  });

  test('the bundle is up to date with its sources', () {
    for (final MapEntry(key: path, value: built) in builtFrom().entries) {
      final file = File(path);
      expect(file.existsSync(), isTrue, reason: '$path is gone: run $rebuild');
      expect(
        fingerprint(file.readAsBytesSync()),
        built,
        reason: '$path changed after the bundle was built: run $rebuild',
      );
    }
  });

  test('the page is an asset of the app and loads the bundle', () {
    final pagePath = MascotModel.appPagePath;
    expect(File(pagePath).existsSync(), isTrue);
    expect(pagePath, startsWith('assets/mascot/'));
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('    - assets/mascot/\n'),
    );
    expect(
      File(pagePath).readAsStringSync(),
      contains('<script src="mascot.bundle.js"></script>'),
    );
    // Three.js asks that its licence travels with it.
    expect(File('assets/mascot/THREE_LICENSE.txt').existsSync(), isTrue);
  });

  test('the page has everything the engine uses', () {
    final page = File(MascotModel.appPagePath).readAsStringSync();
    final engine =
        File(
          'lib/features/mascot/presentation/services/mascot_engine_webview.dart',
        ).readAsStringSync();

    // The channel the page posts to, and the bundle's name for itself.
    expect(page, contains('window.${WebViewMascotPage.channelName}'));
    expect(File(bundlePath).readAsStringSync(), contains('var MascotBundle='));
    expect(page, contains('window.MascotBundle.mountMascot('));

    // Every bridge function the engine runs is defined in the page.
    final bridgeCalls = {
      for (final match in RegExp(r'mascotBridge\.(\w+)\(').allMatches(engine))
        match.group(1)!,
    };
    expect(
      bridgeCalls,
      containsAll(['mount', 'call', 'playExercise', 'stats', 'dispose']),
    );
    for (final name in bridgeCalls) {
      expect(page, contains('$name: function ('), reason: 'mascotBridge.$name');
    }

    // Every message the page posts is one the engine reads.
    final posted = {
      for (final match in RegExp(r"type: '(\w+)'").allMatches(page))
        match.group(1)!,
    };
    expect(posted, {'loaded', 'ready', 'failed', 'count', 'done', 'stats'});
    for (final type in posted) {
      expect(engine, contains("case '$type':"), reason: type);
    }
  });

  test('the character has every function the engine calls by name', () {
    final engine =
        File(
          'lib/features/mascot/presentation/services/mascot_engine_webview.dart',
        ).readAsStringSync();
    final script = File('web/mascot/mascot.js').readAsStringSync();
    final offered = script.substring(
      script.indexOf('export async function mountMascot'),
    );

    final called = {
      for (final match in RegExp(r"_call\(\s*'(\w+)'").allMatches(engine))
        match.group(1)!,
    };
    expect(called, isNotEmpty);
    for (final name in called) {
      expect(offered, contains('    $name: ('), reason: name);
    }
  });
}
