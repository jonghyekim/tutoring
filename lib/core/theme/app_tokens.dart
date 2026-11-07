import 'package:flutter/material.dart';

abstract final class AppSpacing {
  static const xxs = 4.0;
  static const xs = 8.0;
  static const sm = 12.0;
  static const md = 16.0;
  static const lg = 20.0;
  static const xl = 24.0;
  static const screen = 28.0;
  static const xxl = 32.0;
}

abstract final class AppRadius {
  static const field = 14.0;
  static const segment = 18.0;
  static const card = 24.0;
}

/// Shared PC layout for every signed-in screen.
///
/// Pages fill the whole window. Top bars, page bodies, and bottom strips share
/// the same side padding, so buttons and headings line up between screens.
abstract final class AppLayout {
  static const horizontalPadding = AppSpacing.xl;
  static const topBarHeight = 64.0;
  static const bodyTopPadding = 28.0;
  static const bodyBottomPadding = 80.0;
}

@immutable
class StudyTogetherTokens extends ThemeExtension<StudyTogetherTokens> {
  const StudyTogetherTokens({required this.ctaShadow});

  final List<BoxShadow> ctaShadow;

  @override
  StudyTogetherTokens copyWith({List<BoxShadow>? ctaShadow}) =>
      StudyTogetherTokens(ctaShadow: ctaShadow ?? this.ctaShadow);

  @override
  StudyTogetherTokens lerp(
    covariant ThemeExtension<StudyTogetherTokens>? other,
    double t,
  ) {
    if (other is! StudyTogetherTokens) return this;
    return StudyTogetherTokens(
      ctaShadow: BoxShadow.lerpList(ctaShadow, other.ctaShadow, t) ?? ctaShadow,
    );
  }
}
