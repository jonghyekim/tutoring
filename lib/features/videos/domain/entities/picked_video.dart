/// A video file the tutor chose on the device, not uploaded yet.
class PickedVideo {
  const PickedVideo({
    required this.name,
    required this.sizeBytes,
    required this.openRead,
  });

  /// File types the backend accepts (see backend/app/video_store.py).
  static const allowedExtensions = ['mp4', 'mov', 'm4v', 'webm'];

  /// Largest upload the backend accepts by default (`VIDEO_MAX_MB`).
  static const maxBytes = 200 * 1024 * 1024;

  final String name;
  final int sizeBytes;

  /// Starts reading the file from the beginning.
  final Stream<List<int>> Function() openRead;

  /// The name without its extension, as a first suggestion for the title.
  String get suggestedTitle {
    final dot = name.lastIndexOf('.');
    return (dot <= 0 ? name : name.substring(0, dot)).trim();
  }

  /// Why this file cannot be uploaded, or null when it can. The backend
  /// checks the same things again.
  String? get error {
    final dot = name.lastIndexOf('.');
    final extension = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
    if (!allowedExtensions.contains(extension)) {
      return 'mp4, mov, m4v, webm 영상만 올릴 수 있어요.';
    }
    if (sizeBytes <= 0) return '영상 파일이 비어 있어요.';
    if (sizeBytes > maxBytes) {
      return '영상은 ${maxBytes ~/ (1024 * 1024)}MB까지 올릴 수 있어요.';
    }
    return null;
  }
}
