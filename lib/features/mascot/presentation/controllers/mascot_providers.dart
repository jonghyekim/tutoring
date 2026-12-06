import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tutoring/features/mascot/presentation/services/mascot_engine.dart';

/// Creates the engine that draws the character. Tests replace it, because
/// the browser's 3D drawing does not exist in a widget test.
final mascotEngineFactoryProvider = Provider<MascotEngineFactory>(
  (_) => createMascotEngine,
);
