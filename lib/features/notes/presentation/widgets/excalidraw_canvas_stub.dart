import 'package:flutter/material.dart';

class ExcalidrawCanvas extends StatelessWidget {
  const ExcalidrawCanvas({
    super.key,
    required this.canvasId,
    required this.noteJson,
  });

  final String canvasId;
  final String noteJson;

  @override
  Widget build(BuildContext context) => const Center(
    child: Text('이 기기에서는 자유 필기 화면을 지원하지 않아요.'),
  );
}
