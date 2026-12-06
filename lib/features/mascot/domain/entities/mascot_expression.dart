/// Which part of the face an expression moves.
enum MascotExpressionGroup {
  emotion('감정'),
  mouth('입 모양'),
  eyes('눈');

  const MascotExpressionGroup(this.label);

  final String label;
}

/// One face control of the character, a number from 0 (off) to 1 (full).
///
/// Each one is a mix of the character's fine face controls, defined in
/// `web/mascot/hamster.js` (`EXPRESSIONS`). [key] is the expression's name
/// there; the names follow the VRM standard, so another character can
/// offer the same set.
enum MascotExpression {
  happy('happy', '기쁨', MascotExpressionGroup.emotion),
  angry('angry', '화남', MascotExpressionGroup.emotion),
  sad('sad', '슬픔', MascotExpressionGroup.emotion),
  relaxed('relaxed', '편안', MascotExpressionGroup.emotion),
  surprised('surprised', '놀람', MascotExpressionGroup.emotion),
  aa('aa', '아', MascotExpressionGroup.mouth),
  ih('ih', '이', MascotExpressionGroup.mouth),
  ou('ou', '우', MascotExpressionGroup.mouth),
  ee('ee', '에', MascotExpressionGroup.mouth),
  oh('oh', '오', MascotExpressionGroup.mouth),
  blink('blink', '두 눈 감기', MascotExpressionGroup.eyes),
  blinkLeft('blinkLeft', '왼눈 윙크', MascotExpressionGroup.eyes),
  blinkRight('blinkRight', '오른눈 윙크', MascotExpressionGroup.eyes);

  const MascotExpression(this.key, this.label, this.group);

  final String key;
  final String label;
  final MascotExpressionGroup group;

  static MascotExpression? fromKey(String key) {
    for (final expression in values) {
      if (expression.key == key) return expression;
    }
    return null;
  }

  static List<MascotExpression> inGroup(MascotExpressionGroup group) => [
    for (final expression in values)
      if (expression.group == group) expression,
  ];
}
