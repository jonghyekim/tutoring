import 'package:tutoring/features/notes/domain/entities/note_asset.dart';

abstract interface class NoteAssetRepository {
  Future<NoteAsset?> pickAndUpload({
    required String classId,
    required String userId,
    required NoteAssetKind kind,
  });
}
