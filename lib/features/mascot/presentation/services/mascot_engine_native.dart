import 'dart:io';

import 'package:tutoring/features/mascot/domain/entities/mascot_framing.dart';
import 'package:tutoring/features/mascot/presentation/services/mascot_engine.dart';
import 'package:tutoring/features/mascot/presentation/services/mascot_engine_stub.dart';
import 'package:tutoring/features/mascot/presentation/services/mascot_engine_webview.dart';

/// Outside the web: the iOS and Android apps draw the character in a
/// WebView. Desktop apps and tests (which run on the computer itself) get
/// the engine that draws nothing.
MascotEngine createPlatformMascotEngine({required MascotFraming framing}) =>
    Platform.isIOS || Platform.isAndroid
        ? WebViewMascotEngine(framing: framing)
        : const UnsupportedMascotEngine();
