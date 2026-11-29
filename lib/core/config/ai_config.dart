import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Compile-time configuration for the AI proxy server.
///
/// Override with `--dart-define=AI_API_BASE_URL=http://host:8000`.
abstract final class AiConfig {
  static const _configuredBaseUrl = String.fromEnvironment(
    'AI_API_BASE_URL',
  );

  static String get apiBaseUrl {
    final configured = _configuredBaseUrl.trim();
    if (configured.isNotEmpty) return _withoutTrailingSlash(configured);
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000';
    }
    return 'http://127.0.0.1:8000';
  }

  static Uri get chatUri => Uri.parse('$apiBaseUrl/api/chat');

  static String _withoutTrailingSlash(String value) =>
      value.endsWith('/') ? value.substring(0, value.length - 1) : value;
}
