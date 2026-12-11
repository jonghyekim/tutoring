import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tutoring/core/theme/app_theme.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_speech.dart';
import 'package:tutoring/features/mascot/presentation/widgets/mascot_bubble.dart';

import 'helpers/screen_sizes.dart';

/// What a stretch guide (step 4) will put in the bubble: every part filled,
/// with long text.
const _guide = MascotSpeech(
  title: '목 옆으로 기울이기',
  message: '이 동작 따라해봐! 고개를 천천히 오른쪽으로 기울이고 열을 센 다음 반대쪽도 해보자.',
  note: '어디에 좋은지와 그 출처를 적는 자리. 두 줄을 넘는 긴 설명이 와도 말풍선 안에서 줄이 바뀐다.',
  actions: [
    MascotSpeechAction(
      reply: MascotReply.accept,
      label: '따라 할게',
      primary: true,
    ),
    MascotSpeechAction(reply: MascotReply.decline, label: '다른 동작'),
  ],
  offersStop: true,
);

Widget _host(
  MascotSpeech speech, {
  double width = MascotBubble.maxWidth,
  ValueChanged<MascotReply>? onReply,
  VoidCallback? onClose,
  VoidCallback? onStop,
  bool withStop = true,
}) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(
    body: Align(
      alignment: Alignment.bottomLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: width),
        child: MascotBubble(
          speech: speech,
          onReply: onReply ?? (_) {},
          onClose: onClose ?? () {},
          onStop: withStop ? onStop ?? () {} : null,
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('shows how far an exercise has got, when told', (tester) async {
    Widget bubble({String? progress, String? hint}) => MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Align(
          alignment: Alignment.bottomLeft,
          child: MascotBubble(
            speech: _guide,
            progress: progress,
            progressHint: hint,
            onReply: (_) {},
            onClose: () {},
          ),
        ),
      ),
    );

    await tester.pumpAtSize(bubble(), TestScreenSizes.phone);
    expect(find.byKey(MascotBubble.progressKey), findsNothing);

    await tester.pumpAtSize(
      bubble(progress: '3 / 10', hint: '10번'),
      TestScreenSizes.phone,
    );
    expect(
      tester.widget<Text>(find.byKey(MascotBubble.progressKey)).data,
      '3 / 10',
    );
    expect(find.text('10번'), findsOneWidget);
    // Between the note and the buttons.
    final progress = tester.getRect(find.byKey(MascotBubble.progressKey));
    expect(
      progress.top,
      greaterThan(tester.getRect(find.textContaining('어디에 좋은지')).bottom),
    );
    expect(progress.bottom, lessThan(tester.getRect(find.text('따라 할게')).top));
    expect(tester.takeException(), isNull);
  });

  testAtScreenSizes(
    'holds a title, a message, a note, two buttons and 그만 보기',
    () => _host(_guide),
    verify: (tester, size) async {
      expect(find.text('목 옆으로 기울이기'), findsOneWidget);
      expect(find.textContaining('이 동작 따라해봐!'), findsOneWidget);
      expect(find.textContaining('어디에 좋은지'), findsOneWidget);
      expect(find.text('따라 할게'), findsOneWidget);
      expect(find.text('다른 동작'), findsOneWidget);
      expect(find.text('그만 보기'), findsOneWidget);
      expect(find.byKey(MascotBubble.closeKey), findsOneWidget);

      final bubble = tester.getRect(find.byType(MascotBubble));
      expect(bubble.width, lessThanOrEqualTo(MascotBubble.maxWidth));
      expect(bubble.bottom, size.height);
      // Every part sits inside the bubble.
      for (final part in [
        find.text('목 옆으로 기울이기'),
        find.text('다른 동작'),
        find.text('그만 보기'),
        find.byKey(MascotBubble.closeKey),
      ]) {
        final rect = tester.getRect(part);
        expect(bubble.expandToInclude(rect), bubble);
      }
    },
  );

  testWidgets('fits beside the mascot on a 390 phone and on a 320 one', (
    tester,
  ) async {
    // Screen width - margins - mascot: 390 - 32 - 96 and 320 - 32 - 96.
    for (final width in [262.0, 192.0]) {
      await tester.pumpAtSize(
        _host(_guide, width: width),
        TestScreenSizes.phone,
      );
      expect(tester.takeException(), isNull);
      expect(tester.getSize(find.byType(MascotBubble)).width, width);
      expect(find.text('따라 할게'), findsOneWidget);
      expect(find.text('그만 보기'), findsOneWidget);
    }
  });

  testWidgets('is only as wide as a short line needs', (tester) async {
    await tester.pumpAtSize(
      _host(const MascotSpeech(message: '잘했어!')),
      TestScreenSizes.phone,
    );
    final size = tester.getSize(find.byType(MascotBubble));
    expect(size.width, lessThan(140));
    expect(size.height, lessThan(60));
    expect(find.byType(FilledButton), findsNothing);
    expect(find.text('그만 보기'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('buttons, close and 그만 보기 report what was pressed', (
    tester,
  ) async {
    final pressed = <String>[];
    await tester.pumpAtSize(
      _host(
        _guide,
        onReply: (reply) => pressed.add(reply.name),
        onClose: () => pressed.add('close'),
        onStop: () => pressed.add('stop'),
      ),
      TestScreenSizes.phone,
    );

    await tester.tap(find.byKey(MascotBubble.replyKey(MascotReply.accept)));
    await tester.tap(find.byKey(MascotBubble.replyKey(MascotReply.decline)));
    await tester.tap(find.byKey(MascotBubble.closeKey));
    await tester.tap(find.byKey(MascotBubble.stopKey));
    expect(pressed, ['accept', 'decline', 'close', 'stop']);
  });

  testWidgets('buttons are at least 48 tall to the finger', (tester) async {
    await tester.pumpAtSize(_host(_guide), TestScreenSizes.phone);
    for (final key in [
      MascotBubble.replyKey(MascotReply.accept),
      MascotBubble.replyKey(MascotReply.decline),
      MascotBubble.stopKey,
      MascotBubble.closeKey,
    ]) {
      expect(tester.getSize(find.byKey(key)).height, greaterThanOrEqualTo(48));
    }
  });

  testWidgets('그만 보기 shows only when the speech offers it', (tester) async {
    await tester.pumpAtSize(
      _host(
        const MascotSpeech(
          message: '안녕!',
          actions: [MascotSpeechAction(reply: MascotReply.accept, label: '응')],
        ),
      ),
      TestScreenSizes.phone,
    );
    expect(find.text('그만 보기'), findsNothing);

    // Offered by the speech, but the screen gives no way to do it.
    await tester.pumpAtSize(
      _host(_guide, withStop: false),
      TestScreenSizes.phone,
    );
    expect(find.text('그만 보기'), findsNothing);
  });
}
