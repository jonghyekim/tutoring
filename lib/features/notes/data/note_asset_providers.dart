import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tutoring/features/notes/data/data_sources/note_asset_remote_data_source.dart';
import 'package:tutoring/features/notes/data/repositories/firebase_note_asset_repository.dart';
import 'package:tutoring/features/notes/domain/repositories/note_asset_repository.dart';

final noteAssetRepositoryProvider = Provider<NoteAssetRepository>((ref) {
  return FirebaseNoteAssetRepository(
    NoteAssetRemoteDataSource(FirebaseStorage.instance),
  );
});
