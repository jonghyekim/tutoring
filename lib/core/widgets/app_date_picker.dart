import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

const _korean = Locale('ko', 'KR');

/// Material date picker with Korean month names and buttons.
///
/// The app declares no locale of its own (its texts are written in Korean
/// directly), so Flutter's built-in dialogs would come up in English. The
/// Korean texts are attached to this dialog only; the rest of the app keeps
/// its text metrics.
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
  builder:
      (context, child) => Localizations.override(
        context: context,
        locale: _korean,
        delegates: GlobalMaterialLocalizations.delegates,
        child: child,
      ),
);
