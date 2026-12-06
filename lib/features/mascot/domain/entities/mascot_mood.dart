import 'package:tutoring/features/mascot/domain/entities/mascot_expression.dart';

/// A ready-made face: a recipe of [MascotExpression] values.
///
/// Expressions that a mood does not list are 0.
enum MascotMood {
  neutral('기본', {}),
  happy('기쁨', {MascotExpression.happy: 1}),
  relaxed('편안', {MascotExpression.relaxed: 1}),
  surprised('놀람', {MascotExpression.surprised: 1}),
  sad('시무룩', {MascotExpression.sad: 1}),
  frown('찡그림', {MascotExpression.angry: 1}),
  sleepy('졸림', {MascotExpression.relaxed: 0.5, MascotExpression.blink: 0.7}),
  yawn('하품', {MascotExpression.aa: 1, MascotExpression.blink: 1});

  const MascotMood(this.label, this.face);

  final String label;
  final Map<MascotExpression, double> face;

  /// Value of [expression] in this mood.
  double valueOf(MascotExpression expression) => face[expression] ?? 0;
}
