enum NoteAssetKind { image, document }

class NoteAsset {
  const NoteAsset({
    required this.kind,
    required this.name,
    required this.mimeType,
    required this.storagePath,
    required this.downloadUrl,
  });

  final NoteAssetKind kind;
  final String name;
  final String mimeType;
  final String storagePath;
  final String downloadUrl;
}
