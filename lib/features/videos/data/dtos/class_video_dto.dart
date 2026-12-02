import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:tutoring/features/videos/domain/entities/class_video.dart';

class ClassVideoDto {
  const ClassVideoDto({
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

  final String id;
  final String classId;
  final String title;
  final String description;
  final String fileId;
  final String fileName;
  final int sizeBytes;
  final double? durationSeconds;
  final int width;
  final int height;
  final bool hasAudio;
  final bool hasThumbnail;
  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory ClassVideoDto.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data() ?? const <String, dynamic>{};
    final epoch = DateTime.fromMillisecondsSinceEpoch(0);
    return ClassVideoDto(
      id: snapshot.id,
      classId: data['classId'] as String? ?? '',
      title: data['title'] as String? ?? '',
      description: data['description'] as String? ?? '',
      fileId: data['fileId'] as String? ?? '',
      fileName: data['fileName'] as String? ?? '',
      // Firestore on the web returns whole numbers as int, others as double.
      sizeBytes: (data['sizeBytes'] as num?)?.toInt() ?? 0,
      durationSeconds: (data['durationSeconds'] as num?)?.toDouble(),
      width: (data['width'] as num?)?.toInt() ?? 0,
      height: (data['height'] as num?)?.toInt() ?? 0,
      hasAudio: data['hasAudio'] as bool? ?? true,
      hasThumbnail: data['hasThumbnail'] as bool? ?? false,
      createdBy: data['createdBy'] as String? ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? epoch,
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate() ?? epoch,
    );
  }

  factory ClassVideoDto.fromDomain(ClassVideo video) => ClassVideoDto(
    id: video.id,
    classId: video.classId,
    title: video.title,
    description: video.description,
    fileId: video.fileId,
    fileName: video.fileName,
    sizeBytes: video.sizeBytes,
    durationSeconds: video.durationSeconds,
    width: video.width,
    height: video.height,
    hasAudio: video.hasAudio,
    hasThumbnail: video.hasThumbnail,
    createdBy: video.createdBy,
    createdAt: video.createdAt,
    updatedAt: video.updatedAt,
  );

  Map<String, Object?> toFirestore() => {
    'classId': classId,
    'title': title,
    'description': description,
    'fileId': fileId,
    'fileName': fileName,
    'sizeBytes': sizeBytes,
    'durationSeconds': durationSeconds,
    'width': width,
    'height': height,
    'hasAudio': hasAudio,
    'hasThumbnail': hasThumbnail,
    'createdBy': createdBy,
    'createdAt': Timestamp.fromDate(createdAt),
    'updatedAt': Timestamp.fromDate(updatedAt),
  };

  /// Null when the document does not point at a file.
  ClassVideo? toDomain() {
    if (fileId.isEmpty) return null;
    return ClassVideo(
      id: id,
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
}
