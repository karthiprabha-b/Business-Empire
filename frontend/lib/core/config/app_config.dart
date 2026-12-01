import 'package:flutter/foundation.dart';

class AppConfig {
  static const String _envApiUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://business-empire-server.onrender.com',
  );

  static String defaultBaseUrl() {
    if (_envApiUrl.isNotEmpty) return _envApiUrl;
    if (kIsWeb) return 'http://localhost:2567';
    return 'https://business-empire-server.onrender.com';
  }

  static String normalizeBaseUrl(String raw) {
    var clean = raw.trim().replaceAll(RegExp(r'/+$'), '');
    if (clean.isEmpty) return defaultBaseUrl();
    if (!clean.startsWith('http://') && !clean.startsWith('https://')) {
      clean = clean.contains('localhost') || clean.startsWith('10.') || clean.startsWith('192.168.')
          ? 'http://$clean'
          : 'https://$clean';
    }
    return clean;
  }

  static String toWebSocketUrl(String httpBase) {
    if (httpBase.startsWith('https://')) {
      return 'wss://${httpBase.substring(8)}';
    }
    if (httpBase.startsWith('http://')) {
      return 'ws://${httpBase.substring(7)}';
    }
    return httpBase;
  }
}
