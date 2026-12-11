/// Files of the mascot under `web/`, relative to the page's base URL.
///
/// They are plain web files, not Flutter assets: the browser loads them
/// only when a character is first shown. See `web/mascot/README.md`.
abstract final class MascotModel {
  /// Our JavaScript that draws the hamster with Three.js. The hamster is
  /// built in code (`web/mascot/hamster.js`), so there is no model file.
  static const scriptPath = 'mascot/mascot.js';
}
