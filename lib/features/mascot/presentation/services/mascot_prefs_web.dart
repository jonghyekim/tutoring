import 'dart:js_interop';

import 'package:tutoring/features/mascot/presentation/services/mascot_prefs.dart';

MascotPrefs createPlatformMascotPrefs() => WebMascotPrefs();

@JS('window.localStorage')
external _Storage? get _localStorage;

extension type _Storage._(JSObject _) implements JSObject {
  external String? getItem(String key);
  external void setItem(String key, String value);
  external void removeItem(String key);
}

/// The choices kept in the browser's localStorage.
///
/// A browser can refuse storage (private windows, blocked site data). Then
/// a choice still works until the page is reloaded.
class WebMascotPrefs implements MascotPrefs {
  WebMascotPrefs() {
    _hidden = _read(_hiddenKey);
    _chatty = !_read(_quietKey);
  }

  static const _hiddenKey = 'mascot.hidden';

  /// Set when remarks are turned off, so a browser that has never chosen
  /// gets them.
  static const _quietKey = 'mascot.quiet';

  bool _hidden = false;
  bool _chatty = true;

  @override
  bool get hidden => _hidden;

  @override
  set hidden(bool value) {
    _hidden = value;
    _write(_hiddenKey, value);
  }

  @override
  bool get chatty => _chatty;

  @override
  set chatty(bool value) {
    _chatty = value;
    _write(_quietKey, !value);
  }

  static bool _read(String key) {
    try {
      return _localStorage?.getItem(key) == '1';
    } catch (_) {
      return false;
    }
  }

  static void _write(String key, bool on) {
    try {
      if (on) {
        _localStorage?.setItem(key, '1');
      } else {
        _localStorage?.removeItem(key);
      }
    } catch (_) {
      // Storage refused: the choice lasts until the page is reloaded.
    }
  }
}
