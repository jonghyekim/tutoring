/// A short body movement the character plays once.
///
/// [key] is the gesture's name in `web/mascot/mascot.js`.
enum MascotGesture {
  nod('nod', '끄덕끄덕'),
  shake('shake', '도리도리'),
  wave('wave', '손 흔들기'),
  cheer('cheer', '만세');

  const MascotGesture(this.key, this.label);

  final String key;
  final String label;
}
