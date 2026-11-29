import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

const _korean = Locale('ko', 'KR');

/// Gives [dialog] Korean texts. The app declares no locale of its own (its
/// texts are written in Korean directly), so Flutter's built-in dialogs would
/// come up in English. The Korean texts are attached to the dialog only; the
/// rest of the app keeps its text metrics.
Widget _inKorean(BuildContext context, Widget? dialog) => Localizations.override(
  context: context,
  locale: _korean,
  delegates: GlobalMaterialLocalizations.delegates,
  child: dialog,
);

/// Material date picker with Korean month names and buttons.
Future<DateTime?> showAppDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  String? helpText,
}) => showDatePicker(
  context: context,
  initialDate: initialDate,
  firstDate: firstDate,
  lastDate: lastDate,
  helpText: helpText,
  builder: _inKorean,
);

/// Material time picker with Korean 오전 / 오후 and buttons.
Future<TimeOfDay?> showAppTimePicker({
  required BuildContext context,
  required TimeOfDay initialTime,
  String? helpText,
}) => showTimePicker(
  context: context,
  initialTime: initialTime,
  helpText: helpText,
  builder: _inKorean,
);
