/// A lecture video the tutor uploaded for the class.
///
/// The bytes live on the backend under [fileId]; this document, stored under
/// `classes/{classId}/videos`, is what the class sees, so the Firestore rules
/// decide who can list and open it.
class ClassVideo {
  const ClassVideo({
    required this.id,
    required this.classId,
    required this.title,
    required this.description,
    required this.fileId,
    required this.fileName,
    required this.sizeBytes,
    required this.durationSeconds,
    required this.width,
    required this.height,
    required this.hasAudio,
    required this.hasThumbnail,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Limits of the input fields. The security rules allow more, so a title
  /// with wide characters is never rejected by the server.
  static const maxTitleLength = 60;
  static const maxDescriptionLength = 500;

  /// Why [title] cannot be saved, or null when it can.
  static String? titleError(String title) =>
      title.trim().isEmpty ? '영상 제목을 입력해주세요.' : null;

  /// Empty for a video that has not been saved yet.
  final String id;
  final String classId;
  final String title;
  final String description;

  /// Id the backend gave the uploaded file.
  final String fileId;

  /// Name of the file the tutor chose, for the tutor's own reference.
  final String fileName;
  final int sizeBytes;

  /// Null when the backend could not tell.
  final double? durationSeconds;

  /// Size as shown (a portrait phone recording is already turned upright).
  final int width;
  final int height;

  /// False for a silent recording; such a video cannot be summarised.
  final bool hasAudio;
  final bool hasThumbnail;
  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Width over height; 16:9 when the size is unknown.
  double get aspectRatio => width > 0 && height > 0 ? width / height : 16 / 9;

  ClassVideo copyWith({String? id}) => ClassVideo(
    id: id ?? this.id,
    classId: classId,
    title: title,
    description: description,
    fileId: fileId,
    fileName: fileName,
    sizeBytes: sizeBytes,
    durationSeconds: durationSeconds,
    width: width,
    height: height,
    hasAudio: hasAudio,
    hasThumbnail: hasThumbnail,
    createdBy: createdBy,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );
}
