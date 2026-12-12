import 'mascot_prefs_stub.dart'
    if (dart.library.js_interop) 'mascot_prefs_web.dart'
    as platform;

/// Remembers what the user chose about the mascot: whether it shows at all
/// ("그만 보기") and whether it makes short remarks ("햄스터 한마디").
///
/// On web the choices are kept in the browser (localStorage), so they stay
/// after a reload and belong to that browser, not to the account. In the
/// mobile apps they live only in memory: closing the app forgets them.
abstract class MascotPrefs {
  bool get hidden;
  set hidden(bool value);

  /// Whether the mascot makes short remarks. Off, it only suggests breaks.
  bool get chatty;
  set chatty(bool value);
}

/// Keeps the choices only while the app runs. Also what tests use.
class MemoryMascotPrefs implements MascotPrefs {
  MemoryMascotPrefs({this.hidden = false, this.chatty = true});

  @override
  bool hidden;

  @override
  bool chatty;
}

MascotPrefs createMascotPrefs() => platform.createPlatformMascotPrefs();
