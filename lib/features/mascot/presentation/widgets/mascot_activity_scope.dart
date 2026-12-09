import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tutoring/features/auth/presentation/controllers/auth_providers.dart';
import 'package:tutoring/features/mascot/presentation/controllers/mascot_providers.dart';

/// Watches the whole app for signs that someone is using it, so the mascot
/// knows how long the learner has been at it.
///
/// Wraps the app once (see `StudyTogetherApp`). Every touch, mouse move,
/// scroll and key press of a signed-in user is reported as activity, and so
/// is the tab or app being covered and shown again. It shows nothing itself.
class MascotActivityScope extends ConsumerStatefulWidget {
  const MascotActivityScope({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<MascotActivityScope> createState() =>
      _MascotActivityScopeState();
}

class _MascotActivityScopeState extends ConsumerState<MascotActivityScope>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // On web `hidden` is another tab or a minimised window; `inactive` is
    // only lost focus, with the page still in view.
    final visible =
        state == AppLifecycleState.resumed ||
        state == AppLifecycleState.inactive;
    ref.read(mascotTalkProvider.notifier).setVisible(visible);
  }

  bool _onKey(KeyEvent event) {
    _touch();
    return false; // Only watching; the key goes on to whoever wants it.
  }

  void _touch() {
    if (ref.read(authStateProvider).asData?.value == null) return;
    ref.read(mascotTalkProvider.notifier).recordActivity();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authStateProvider.select((auth) => auth.asData?.value?.uid), (
      previous,
      next,
    ) {
      if (previous != null && next != previous) {
        ref.read(mascotTalkProvider.notifier).signedOut();
      }
    });
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _touch(),
      onPointerMove: (_) => _touch(),
      onPointerHover: (_) => _touch(),
      onPointerSignal: (_) => _touch(),
      child: widget.child,
    );
  }
}
