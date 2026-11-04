import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_ui_auth/firebase_ui_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tutoring/app/study_together_app.dart';
import 'package:tutoring/firebase_options.dart';
import 'package:tutoring/setup_required_screen.dart';

Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  } catch (error) {
    runApp(SetupRequiredApp(error: error.toString()));
    return;
  }
  FirebaseUIAuth.configureProviders([EmailAuthProvider()]);
  runApp(const ProviderScope(child: StudyTogetherApp()));
}
