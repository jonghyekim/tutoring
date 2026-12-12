import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_exercise.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_framing.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_gesture.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_stats.dart';
import 'package:tutoring/features/mascot/domain/mascot_model.dart';
import 'package:tutoring/features/mascot/presentation/services/mascot_engine.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// The page that draws the character (`assets/mascot/index.html`), as
/// [WebViewMascotEngine] uses it. Tests put a fake one in its place.
abstract class MascotPage {
  /// Opens the page. [onMessage] gets every text the page posts;
  /// [onError] is called when the page could not be opened.
  void open({
    required void Function(String message) onMessage,
    required void Function(String reason) onError,
  });

  /// Runs [script] in the page.
  void run(String script);

  /// The picture of the page.
  Widget buildView(BuildContext context);

  /// Lets the page go.
  void close();
}

/// The character in the mobile apps: the same Three.js hamster as on web,
/// drawn by a small page inside a WebView.
///
/// The page and this engine talk in text. The engine runs the page's
/// `mascotBridge` functions; the page posts JSON messages back:
/// `loaded` (the script is there), `ready` (the character stands, with
/// what it offers), `failed`, `count` and `done` (an exercise), `stats`.
class WebViewMascotEngine implements MascotEngine {
  WebViewMascotEngine({
    required MascotFraming framing,
    MascotPage Function()? createPage,
  }) : _framing = framing,
       _createPage = createPage ?? WebViewMascotPage.new;

  final MascotPage Function() _createPage;
  final _ready = Completer<MascotCapabilities>();
  MascotFraming _framing;
  int _maxFps = 60;

  /// What the character was mounted with, to catch up on what changed
  /// while it was being mounted.
  MascotFraming? _mountedFraming;
  int? _mountedMaxFps;

  MascotPage? _page;
  bool _standing = false;
  bool _disposed = false;

  /// Goes up with every exercise started or stopped; the page sends it
  /// back with its news, so news of an earlier exercise can be dropped.
  int _exerciseRun = 0;
  void Function(int count)? _onCount;
  void Function()? _onDone;
  MascotStats? _stats;

  @override
  bool get isSupported => true;

  @override
  Future<MascotCapabilities> get ready => _ready.future;

  @override
  Widget buildView(BuildContext context) {
    final page = _page ??= _open();
    // Touches belong to the Flutter widgets around the character.
    return IgnorePointer(child: page.buildView(context));
  }

  MascotPage _open() =>
      _createPage()..open(onMessage: _onMessage, onError: _fail);

  void _fail(String reason) {
    if (_disposed || _ready.isCompleted) return;
    _ready.completeError(MascotLoadException(reason));
  }

  void _onMessage(String text) {
    if (_disposed) return;
    final Object? message;
    try {
      message = jsonDecode(text);
    } on FormatException {
      return;
    }
    if (message is! Map<String, dynamic>) return;
    switch (message['type']) {
      case 'loaded':
        // Also after the page had to be loaded again: the character that
        // stood there is gone.
        _standing = false;
        _mountedFraming = _framing;
        _mountedMaxFps = _maxFps;
        _page?.run(
          'mascotBridge.mount(${jsonEncode({'framing': _framing.key, 'maxFps': _maxFps})})',
        );
      case 'ready':
        _standing = true;
        if (_framing != _mountedFraming) _call('setFraming', [_framing.key]);
        if (_maxFps != _mountedMaxFps) _call('setMaxFps', [_maxFps]);
        if (!_ready.isCompleted) {
          _ready.complete(
            MascotCapabilities(
              expressions: _strings(message['expressions']),
              morphs: _strings(message['morphs']),
              gestures: _strings(message['gestures']),
              exercises: _strings(message['exercises']),
            ),
          );
        }
      case 'failed':
        _fail('${message['message']}');
      case 'count':
        final count = message['count'];
        if (message['run'] == _exerciseRun && count is num) {
          _onCount?.call(count.toInt());
        }
      case 'done':
        if (message['run'] == _exerciseRun) _onDone?.call();
      case 'stats':
        final stats = message['stats'];
        if (stats is Map<String, dynamic>) _stats = _statsOf(stats);
    }
  }

  static List<String> _strings(Object? value) => [
    if (value is List)
      for (final item in value)
        if (item is String) item,
  ];

  static MascotStats _statsOf(Map<String, dynamic> stats) {
    double number(String key) => (stats[key] as num?)?.toDouble() ?? 0;
    final heap = number('jsHeapMb');
    return MascotStats(
      fps: number('fps'),
      cpuMsPerFrame: number('cpuMs'),
      triangles: number('triangles').round(),
      drawCalls: number('drawCalls').round(),
      // The page reports -1 where the browser does not tell.
      jsHeapMb: heap < 0 ? null : heap,
      loadMs: number('loadMs'),
      bufferWidth: number('bufferWidth').round(),
      bufferHeight: number('bufferHeight').round(),
    );
  }

  /// Calls one function of the character in the page. Does nothing until
  /// the character stands, like the web engine.
  void _call(String name, List<Object?> arguments) {
    if (!_standing) return;
    _page?.run(
      'mascotBridge.call(${jsonEncode(name)}, ${jsonEncode(arguments)})',
    );
  }

  @override
  void setExpression(String key, double value) =>
      _call('setExpression', [key, value]);

  @override
  void setMorph(String name, double value) => _call('setMorph', [name, value]);

  @override
  void resetFace() => _call('resetFace', const []);

  @override
  void setLook(double x, double y) => _call('setLook', [x, y]);

  @override
  void releaseLook() => _call('releaseLook', const []);

  @override
  void playGesture(MascotGesture gesture) =>
      _call('playGesture', [gesture.key]);

  @override
  void playExercise(
    MascotExercise exercise, {
    void Function(int count)? onCount,
    void Function()? onDone,
  }) {
    if (!_standing) return;
    final run = ++_exerciseRun;
    _onCount = onCount;
    _onDone = onDone;
    _page?.run('mascotBridge.playExercise(${jsonEncode(exercise.key)}, $run)');
  }

  @override
  void stopExercise() {
    _exerciseRun++;
    _onCount = null;
    _onDone = null;
    _call('stopExercise', const []);
  }

  @override
  void setFraming(MascotFraming framing) {
    _framing = framing;
    _call('setFraming', [framing.key]);
  }

  @override
  void setMaxFps(int fps) {
    _maxFps = fps;
    _call('setMaxFps', [fps]);
  }

  /// The numbers the page sent last. Asking also has the page send new
  /// ones, so they are one question behind.
  @override
  MascotStats? readStats() {
    if (!_standing) return null;
    _page?.run('mascotBridge.stats()');
    return _stats;
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _standing = false;
    _onCount = null;
    _onDone = null;
    _page?.close();
    _page = null;
  }
}

/// [MascotPage] in a real WebView (iOS and Android).
class WebViewMascotPage implements MascotPage {
  /// Name of the channel the page posts to (`MascotBridge.postMessage`).
  static const channelName = 'MascotBridge';

  WebViewController? _controller;

  @override
  void open({
    required void Function(String message) onMessage,
    required void Function(String reason) onError,
  }) {
    final controller = WebViewController();
    _controller = controller;
    unawaited(_load(controller, onMessage, onError));
  }

  Future<void> _load(
    WebViewController controller,
    void Function(String message) onMessage,
    void Function(String reason) onError,
  ) async {
    try {
      await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
      // See-through, so the screen behind the character shows.
      await controller.setBackgroundColor(const Color(0x00000000));
      await controller.addJavaScriptChannel(
        channelName,
        onMessageReceived: (message) => onMessage(message.message),
      );
      await controller.setNavigationDelegate(
        NavigationDelegate(
          onWebResourceError: (error) {
            if (!(error.isForMainFrame ?? true)) return;
            // iOS may stop a page's process to free memory, mostly while
            // the app is in the background. Loading the page again brings
            // the character back.
            if (error.errorType ==
                WebResourceErrorType.webContentProcessTerminated) {
              unawaited(controller.reload().catchError((Object _) {}));
              return;
            }
            onError(error.description);
          },
        ),
      );
      await controller.loadFlutterAsset(MascotModel.appPagePath);
    } catch (error) {
      onError('$error');
    }
  }

  @override
  void run(String script) {
    final controller = _controller;
    if (controller == null) return;
    // A page that is gone has nobody to tell.
    unawaited(controller.runJavaScript(script).catchError((Object _) {}));
  }

  @override
  Widget buildView(BuildContext context) =>
      WebViewWidget(controller: _controller!);

  @override
  void close() {
    final controller = _controller;
    if (controller == null) return;
    _controller = null;
    // Frees the character's drawing memory now, without waiting for the
    // WebView itself to be collected.
    unawaited(
      controller
          .runJavaScript('mascotBridge.dispose()')
          .catchError((Object _) {})
          .then((_) => controller.loadRequest(Uri.parse('about:blank')))
          .catchError((Object _) {}),
    );
  }
}
