/// "0:42", "12:05", "1:02:03".
String videoTimeLabel(Duration time) {
  final total = time.inSeconds < 0 ? 0 : time.inSeconds;
  final hours = total ~/ 3600;
  final minutes = total % 3600 ~/ 60;
  final seconds = (total % 60).toString().padLeft(2, '0');
  if (hours == 0) return '$minutes:$seconds';
  return '$hours:${minutes.toString().padLeft(2, '0')}:$seconds';
}

/// Length of a video as [videoTimeLabel], or null when it is unknown.
String? videoDurationLabel(double? seconds) =>
    seconds == null || seconds <= 0
        ? null
        : videoTimeLabel(Duration(milliseconds: (seconds * 1000).round()));

/// "850KB", "23.4MB", "1.2GB".
String fileSizeLabel(int bytes) {
  const kb = 1024;
  const mb = kb * 1024;
  const gb = mb * 1024;
  if (bytes < mb) return '${(bytes / kb).ceil()}KB';
  if (bytes < gb) return '${_oneDecimal(bytes / mb)}MB';
  return '${_oneDecimal(bytes / gb)}GB';
}

String _oneDecimal(double value) {
  final text = value.toStringAsFixed(1);
  return text.endsWith('.0') ? text.substring(0, text.length - 2) : text;
}
