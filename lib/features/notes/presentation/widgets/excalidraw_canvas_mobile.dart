import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

class ExcalidrawCanvas extends StatefulWidget {
  const ExcalidrawCanvas({
    super.key,
    required this.canvasId,
    required this.noteJson,
  });

  final String canvasId;
  final String noteJson;

  @override
  State<ExcalidrawCanvas> createState() => _ExcalidrawCanvasState();
}

class _ExcalidrawCanvasState extends State<ExcalidrawCanvas> {
  late final WebViewController _controller;
  var _loading = true;

  @override
  void initState() {
    super.initState();
    _controller =
        WebViewController()
          ..setJavaScriptMode(JavaScriptMode.unrestricted)
          ..setNavigationDelegate(
            NavigationDelegate(
              onPageFinished: (_) async {
                await _controller.runJavaScript('''
                  window.setTugetherCanvasId(${jsonEncode(widget.canvasId)});
                  window.setTugetherNote(${jsonEncode(widget.noteJson)});
                ''');
                if (mounted) setState(() => _loading = false);
              },
            ),
          )
          ..loadFlutterAsset('assets/excalidraw/index.html');
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      WebViewWidget(controller: _controller),
      if (_loading) const Center(child: CircularProgressIndicator()),
    ],
  );
}
