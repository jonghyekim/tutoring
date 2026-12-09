import 'dart:async';
import 'dart:ui';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tutoring/core/theme/app_theme.dart';
import 'package:tutoring/features/auth/domain/entities/auth_user.dart';
import 'package:tutoring/features/auth/presentation/controllers/auth_providers.dart';
import 'package:tutoring/features/mascot/domain/usage_tracker.dart';
import 'package:tutoring/features/mascot/presentation/controllers/mascot_providers.dart';
import 'package:tutoring/features/mascot/presentation/widgets/mascot_activity_scope.dart';
import 'package:tutoring/features/mascot/presentation/widgets/mascot_bubble.dart';
import 'package:tutoring/features/mascot/presentation/widgets/mascot_corner.dart';

import 'helpers/fake_mascot_engine.dart';
import 'helpers/fake_repositories.dart';
import 'helpers/screen_sizes.dart';

/// The app shell around one screen with the mascot, on a clock and a
/// sign-in state the test moves by hand.
class _Rig {
  DateTime now = DateTime(2026, 12, 6, 14);
  final auth = StreamController<AuthUser?>();

  void pass({int minutes = 0, int seconds = 0}) =>
      now = now.add(Duration(minutes: minutes, seconds: seconds));

  Widget app() => ProviderScope(
    overrides: [
      ...fakeMascotOverrides(clock: () => now),
      authStateProvider.overrideWith((ref) => auth.stream),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => MascotActivityScope(child: child!),
      home: const Scaffold(
        floatingActionButton: MascotCorner(),
        floatingActionButtonLocation: FloatingActionButtonLocation.startFloat,
        body: Center(child: TextField()),
      ),
    ),
  );

  Future<void> pump(WidgetTester tester, {AuthUser? user = tuteeUser}) async {
    addTearDown(auth.close);
    auth.add(user);
    await tester.pumpAtSize(app(), TestScreenSizes.desktop);
  }

  UsageTracker usage(WidgetTester tester) => ProviderScope.containerOf(
    tester.element(find.byType(MaterialApp)),
  ).read(mascotTalkProvider.notifier).usage;

  /// A tap on an empty part of the page every 30 seconds for [minutes].
  Future<void> tapFor(WidgetTester tester, int minutes) async {
    for (var step = 0; step <= minutes * 2; step++) {
      if (step > 0) pass(seconds: 30);
      await tester.tapAt(const Offset(700, 100));
    }
    await tester.pumpAndSettle();
  }
}

void main() {
  testWidgets('25 minutes of touches make the mascot speak up', (tester) async {
    final rig = _Rig();
    await rig.pump(tester);

    await rig.tapFor(tester, 24);
    expect(rig.usage(tester).used, const Duration(minutes: 24));
    expect(find.byType(MascotBubble), findsNothing);

    rig.pass(minutes: 1);
    await tester.tapAt(const Offset(700, 100));
    await tester.pumpAndSettle();
    expect(find.textContaining('벌써 25분째 공부 중이야.'), findsOneWidget);
    expect(find.text('나중에'), findsOneWidget);

    await tester.pump(MascotCorner.calmDelay);
  });

  testWidgets('mouse moves, scrolling and keys count as use', (tester) async {
    final rig = _Rig();
    await rig.pump(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(700, 100));
    addTearDown(mouse.removePointer);

    await mouse.moveTo(const Offset(710, 100));
    rig.pass(minutes: 1);
    await mouse.moveTo(const Offset(720, 100));
    expect(rig.usage(tester).used, const Duration(minutes: 1));

    rig.pass(minutes: 1);
    await tester.sendEventToBinding(
      const PointerScrollEvent(
        position: Offset(720, 100),
        scrollDelta: Offset(0, 20),
      ),
    );
    expect(rig.usage(tester).used, const Duration(minutes: 2));

    rig.pass(minutes: 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    expect(rig.usage(tester).used, const Duration(minutes: 3));
  });

  testWidgets('a key still reaches the field it was typed into', (
    tester,
  ) async {
    final rig = _Rig();
    await rig.pump(tester);
    await tester.tap(find.byType(TextField));
    await tester.pump();
    await tester.enterText(find.byType(TextField), '안녕');
    expect(find.text('안녕'), findsOneWidget);
  });

  testWidgets('nothing counts before signing in', (tester) async {
    final rig = _Rig();
    await rig.pump(tester, user: null);
    await rig.tapFor(tester, 26);
    expect(rig.usage(tester).used, Duration.zero);
    expect(find.byType(MascotBubble), findsNothing);
  });

  testWidgets('signing out starts the count again', (tester) async {
    final rig = _Rig();
    await rig.pump(tester);
    await rig.tapFor(tester, 10);
    expect(rig.usage(tester).used, const Duration(minutes: 10));

    rig.auth.add(null);
    await tester.pump();
    await tester.pump();
    expect(rig.usage(tester).used, Duration.zero);
  });

  testWidgets('time with the tab covered is left out', (tester) async {
    final rig = _Rig();
    await rig.pump(tester);
    void lifecycle(AppLifecycleState state) =>
        tester.binding.handleAppLifecycleStateChanged(state);
    await rig.tapFor(tester, 10);

    // Only losing focus (another window in front, page still in view)
    // keeps counting.
    lifecycle(AppLifecycleState.inactive);
    expect(rig.usage(tester).isVisible, isTrue);

    // Another tab: covered for 3 minutes.
    lifecycle(AppLifecycleState.hidden);
    expect(rig.usage(tester).isVisible, isFalse);
    rig.pass(minutes: 3);
    lifecycle(AppLifecycleState.inactive);
    lifecycle(AppLifecycleState.resumed);
    expect(rig.usage(tester).isVisible, isTrue);

    rig.pass(seconds: 30);
    await tester.tapAt(const Offset(700, 100));
    expect(
      rig.usage(tester).used,
      const Duration(minutes: 10, seconds: 30),
    );
  });
}
