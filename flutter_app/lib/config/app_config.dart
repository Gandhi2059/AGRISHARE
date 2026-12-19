import 'package:flutter/foundation.dart';

class AppConfig {
  // Pass via `--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_PUBLISHABLE_KEY=...`
  // or replace the default values locally during development.
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: '',
  );

  static const String supabasePublishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
    defaultValue: '',
  );

  static const String _envApiServerUrl = String.fromEnvironment(
    'API_SERVER_URL',
    defaultValue: '',
  );

  static const String webServerUrl = 'http://localhost:5000';
  static const String androidServerUrl = 'http://10.0.2.2:5000';

  static String get serverUrl {
    if (_envApiServerUrl.trim().isNotEmpty) {
      return _envApiServerUrl.trim();
    }
    if (kIsWeb) {
      return webServerUrl;
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return androidServerUrl;
    }
    return webServerUrl;
  }

  static String get baseUrl => '$serverUrl/api';

  static bool get isSupabaseConfigured =>
      supabaseUrl.trim().isNotEmpty &&
      supabasePublishableKey.trim().isNotEmpty;
}
