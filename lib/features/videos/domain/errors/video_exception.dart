/// A video could not be uploaded, saved or removed; [message] is written for
/// the user.
class VideoException implements Exception {
  const VideoException(this.message);

  final String message;

  @override
  String toString() => message;
}
