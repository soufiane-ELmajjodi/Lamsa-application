import 'package:flutter/foundation.dart';

/// Where the Lamsa API lives.
///
/// Override at build time when the API is not on the dev machine:
///   flutter run --dart-define=API_BASE_URL=http://192.168.1.10:4001/api/v1
abstract final class AppConfig {
  static const _override = String.fromEnvironment('API_BASE_URL');

  static String get apiBaseUrl {
    if (_override.isNotEmpty) return _override;
    // The Android emulator reaches the host through 10.0.2.2, not localhost.
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:4001/api/v1';
    }
    return 'http://localhost:4001/api/v1';
  }

  /// Resolves an API media path (e.g. `/uploads/…`) to an absolute URL.
  static String mediaUrl(String url) {
    if (url.isEmpty ||
        url.startsWith('http://') ||
        url.startsWith('https://') ||
        url.startsWith('data:')) {
      return url;
    }
    final base = apiBaseUrl;
    final origin = base.endsWith('/api/v1')
        ? base.substring(0, base.length - '/api/v1'.length)
        : base;
    return url.startsWith('/') ? '$origin$url' : '$origin/$url';
  }
}
