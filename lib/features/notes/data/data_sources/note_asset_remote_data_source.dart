import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';

class NoteAssetRemoteDataSource {
  NoteAssetRemoteDataSource(this._storage);

  final FirebaseStorage _storage;

  Future<({String storagePath, String downloadUrl})> upload({
    required String classId,
    required String userId,
    required String fileName,
    required String mimeType,
    required Uint8List bytes,
  }) async {
    final safeName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9가-힣._-]'), '_');
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final path = 'classes/$classId/note-assets/$userId/${stamp}_$safeName';
    final reference = _storage.ref(path);
    final snapshot = await reference.putData(
      bytes,
      SettableMetadata(contentType: mimeType),
    );
    return (
      storagePath: snapshot.ref.fullPath,
      downloadUrl: await snapshot.ref.getDownloadURL(),
    );
  }
}
