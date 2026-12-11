/// How heavy the character is to draw, measured in the browser.
class MascotStats {
  const MascotStats({
    required this.fps,
    required this.cpuMsPerFrame,
    required this.triangles,
    required this.drawCalls,
    required this.jsHeapMb,
    required this.loadMs,
    required this.bufferWidth,
    required this.bufferHeight,
  });

  /// Pictures drawn per second over the last second.
  final double fps;

  /// Time our code spends on one picture (moving the character and handing
  /// it to the graphics card), in milliseconds.
  final double cpuMsPerFrame;

  final int triangles;
  final int drawCalls;

  /// Memory the page's JavaScript uses, in MB. Null where the browser does
  /// not report it (only Chrome does).
  final double? jsHeapMb;

  /// Time to build the character and draw its first picture, in
  /// milliseconds.
  final double loadMs;

  /// Size of the drawn picture in real pixels.
  final int bufferWidth;
  final int bufferHeight;
}
