/// How much of the character the picture shows.
///
/// [key] is the framing's name in `web/mascot/mascot.js`.
enum MascotFraming {
  face('face', '얼굴'),
  bust('bust', '상반신'),
  full('full', '전신');

  const MascotFraming(this.key, this.label);

  final String key;
  final String label;
}
