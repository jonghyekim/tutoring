/// Where the mascot's files are.
///
/// On web they are plain web files under `web/`, not Flutter assets: the
/// browser loads them only when a character is first shown. The mobile
/// apps carry one page with all of it as a Flutter asset. See
/// `web/mascot/README.md`.
abstract final class MascotModel {
  /// Our JavaScript that draws the hamster with Three.js, relative to the
  /// web page's base URL. The hamster is built in code
  /// (`web/mascot/hamster.js`), so there is no model file.
  static const scriptPath = 'mascot/mascot.js';

  /// The page the mobile apps open in a WebView (a Flutter asset). Its
  /// script `mascot.bundle.js` is built from the web files by
  /// `tool/build_mascot_bundle.mjs`.
  static const appPagePath = 'assets/mascot/index.html';
}
