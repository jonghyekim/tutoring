// ignore_for_file: deprecated_member_use

import 'dart:convert';
import 'dart:html' as html;
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';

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
  late final String _viewType;

  @override
  void initState() {
    super.initState();
    _viewType = 'excalidraw-${widget.canvasId}-${identityHashCode(this)}';
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (_) {
      final canvas = Uri.encodeQueryComponent(widget.canvasId);
      final frame = html.IFrameElement()
        ..src = '/assets/assets/excalidraw/index.html?canvas=$canvas'
        ..style.border = '0'
        ..style.width = '100%'
        ..style.height = '100%'
        ..setAttribute('allow', 'clipboard-read; clipboard-write')
        ..setAttribute('title', 'Excalidraw 자유 필기');
      frame.onLoad.listen((_) {
        void sendNote() => frame.contentWindow?.postMessage(
          jsonEncode({'type': 'tugether-note', 'payload': widget.noteJson}),
          html.window.location.origin,
        );

        sendNote();
        Future<void>.delayed(const Duration(milliseconds: 100), sendNote);
        Future<void>.delayed(const Duration(milliseconds: 350), sendNote);
      });
      return frame;
    });
  }

  @override
  Widget build(BuildContext context) => HtmlElementView(viewType: _viewType);
}
