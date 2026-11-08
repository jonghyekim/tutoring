import 'package:file_picker/file_picker.dart';
import 'package:tutoring/features/notes/data/data_sources/note_asset_remote_data_source.dart';
import 'package:tutoring/features/notes/domain/entities/note_asset.dart';
import 'package:tutoring/features/notes/domain/repositories/note_asset_repository.dart';

class FirebaseNoteAssetRepository implements NoteAssetRepository {
  FirebaseNoteAssetRepository(this._remoteDataSource);

  static const maxBytes = 20 * 1024 * 1024;

  final NoteAssetRemoteDataSource _remoteDataSource;

  @override
  Future<NoteAsset?> pickAndUpload({
    required String classId,
    required String userId,
    required NoteAssetKind kind,
  }) async {
    final extensions =
        kind == NoteAssetKind.image
            ? const ['jpg', 'jpeg', 'png', 'gif', 'webp']
            : const ['pdf', 'ppt', 'pptx'];
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: extensions,
      allowMultiple: false,
      withData: true,
    );
    if (result == null) return null;

    final file = result.files.single;
    final bytes = file.bytes;
    if (bytes == null) throw StateError('file-bytes-unavailable');
    if (bytes.length > maxBytes) throw StateError('file-too-large');
    final extension = file.extension?.toLowerCase() ?? '';
    final mimeType = _mimeType(extension);
    final uploaded = await _remoteDataSource.upload(
      classId: classId,
      userId: userId,
      fileName: file.name,
      mimeType: mimeType,
      bytes: bytes,
    );
    return NoteAsset(
      kind: kind,
      name: file.name,
      mimeType: mimeType,
      storagePath: uploaded.storagePath,
      downloadUrl: uploaded.downloadUrl,
    );
  }

  String _mimeType(String extension) => switch (extension) {
    'jpg' || 'jpeg' => 'image/jpeg',
    'png' => 'image/png',
    'gif' => 'image/gif',
    'webp' => 'image/webp',
    'pdf' => 'application/pdf',
    'ppt' => 'application/vnd.ms-powerpoint',
    'pptx' =>
      'application/vnd.openxmlformats-officedocument.presentationml.presentation',
    _ => 'application/octet-stream',
  };
}
