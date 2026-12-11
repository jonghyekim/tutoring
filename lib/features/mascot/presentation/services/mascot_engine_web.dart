import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/rendering.dart' show PlatformViewHitTestBehavior;
import 'package:flutter/widgets.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_exercise.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_framing.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_gesture.dart';
import 'package:tutoring/features/mascot/domain/entities/mascot_stats.dart';
import 'package:tutoring/features/mascot/domain/mascot_model.dart';
import 'package:tutoring/features/mascot/presentation/services/mascot_engine.dart';

MascotEngine createPlatformMascotEngine({required MascotFraming framing}) =>
    WebMascotEngine(framing: framing);

/// Address the page's relative links are resolved against (the `<base>` tag
/// of `web/index.html`).
@JS('document.baseURI')
external String get _documentBaseUri;

/// `web/mascot/mascot.js` as a JavaScript module.
extension type _MascotModule._(JSObject _) implements JSObject {
  external JSPromise<_MascotHandle> mountMascot(
    JSObject container,
    _MountOptions options,
  );
}

extension type _MountOptions._(JSObject _) implements JSObject {
  external factory _MountOptions({String framing, int maxFps});
}

/// The object `mountMascot` returns.
extension type _MascotHandle._(JSObject _) implements JSObject {
  external JSArray<JSString> expressionNames();
  external JSArray<JSString> morphNames();
  external JSArray<JSString> gestureNames();
  external JSArray<JSString> exerciseNames();
  external void setExpression(String name, double value);
  external void setMorph(String name, double value);
  external void resetFace();
  external void setLook(double x, double y);
  external void releaseLook();
  external bool playGesture(String name);
  external bool playExercise(
    String name,
    JSFunction onCount,
    JSFunction onDone,
  );
  external void stopExercise();
  external void setFraming(String framing);
  external void setMaxFps(int fps);
  external _JsStats getStats();
  external void dispose();
}

extension type _JsStats._(JSObject _) implements JSObject {
  external double get fps;
  external double get cpuMs;
  external double get triangles;
  external double get drawCalls;
  external double get jsHeapMb;
  external double get loadMs;
  external double get bufferWidth;
  external double get bufferHeight;
}

extension type _HtmlElement._(JSObject _) implements JSObject {
  external _CssStyle get style;
}

extension type _CssStyle._(JSObject _) implements JSObject {
  external set width(String value);
  external set height(String value);
  external set pointerEvents(String value);
}

List<String> _strings(JSArray<JSString> array) => [
  for (final item in array.toDart) item.toDart,
];

/// The character drawn by Three.js in an HTML element that Flutter places
/// inside the page.
class WebMascotEngine implements MascotEngine {
  WebMascotEngine({required MascotFraming framing}) : _framing = framing;

  final _ready = Completer<MascotCapabilities>();
  MascotFraming _framing;
  int _maxFps = 60;
  _MascotHandle? _handle;
  bool _disposed = false;

  @override
  bool get isSupported => true;

  @override
  Future<MascotCapabilities> get ready => _ready.future;

  @override
  Widget buildView(BuildContext context) => HtmlElementView.fromTagName(
    tagName: 'div',
    // Touches belong to the Flutter widgets around the character.
    hitTestBehavior: PlatformViewHitTestBehavior.transparent,
    onElementCreated: _onElementCreated,
  );

  void _onElementCreated(Object element) {
    final container = element as JSObject;
    _HtmlElement._(container).style
      ..width = '100%'
      ..height = '100%'
      ..pointerEvents = 'none';
    unawaited(_mount(container));
  }

  Future<void> _mount(JSObject container) async {
    try {
      final base = Uri.parse(_documentBaseUri);
      final module = _MascotModule._(
        await importModule(
          base.resolve(MascotModel.scriptPath).toString().toJS,
        ).toDart,
      );
      final handle =
          await module
              .mountMascot(
                container,
                _MountOptions(framing: _framing.key, maxFps: _maxFps),
              )
              .toDart;
      if (_disposed) {
        handle.dispose();
        return;
      }
      // Flutter made a new element (the view moved in the tree): the
      // character in the old one is gone with it.
      _handle?.dispose();
      _handle = handle;
      if (!_ready.isCompleted) {
        _ready.complete(
          MascotCapabilities(
            expressions: _strings(handle.expressionNames()),
            morphs: _strings(handle.morphNames()),
            gestures: _strings(handle.gestureNames()),
            exercises: _strings(handle.exerciseNames()),
          ),
        );
      }
    } catch (error) {
      if (!_ready.isCompleted) {
        _ready.completeError(MascotLoadException('$error'));
      }
    }
  }

  @override
  void setExpression(String key, double value) =>
      _handle?.setExpression(key, value);

  @override
  void setMorph(String name, double value) => _handle?.setMorph(name, value);

  @override
  void resetFace() => _handle?.resetFace();

  @override
  void setLook(double x, double y) => _handle?.setLook(x, y);

  @override
  void releaseLook() => _handle?.releaseLook();

  @override
  void playGesture(MascotGesture gesture) => _handle?.playGesture(gesture.key);

  @override
  void playExercise(
    MascotExercise exercise, {
    void Function(int count)? onCount,
    void Function()? onDone,
  }) {
    void counted(JSNumber count) => onCount?.call(count.toDartInt);
    void done() => onDone?.call();
    _handle?.playExercise(exercise.key, counted.toJS, done.toJS);
  }

  @override
  void stopExercise() => _handle?.stopExercise();

  @override
  void setFraming(MascotFraming framing) {
    _framing = framing;
    _handle?.setFraming(framing.key);
  }

  @override
  void setMaxFps(int fps) {
    _maxFps = fps;
    _handle?.setMaxFps(fps);
  }

  @override
  MascotStats? readStats() {
    final handle = _handle;
    if (handle == null) return null;
    final stats = handle.getStats();
    final heap = stats.jsHeapMb;
    return MascotStats(
      fps: stats.fps,
      cpuMsPerFrame: stats.cpuMs,
      triangles: stats.triangles.round(),
      drawCalls: stats.drawCalls.round(),
      jsHeapMb: heap < 0 ? null : heap,
      loadMs: stats.loadMs,
      bufferWidth: stats.bufferWidth.round(),
      bufferHeight: stats.bufferHeight.round(),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _handle?.dispose();
    _handle = null;
  }
}
