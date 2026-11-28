import 'package:flutter/foundation.dart';

class AppConfig {
  const AppConfig._();

  static const String _envBaseUrl = String.fromEnvironment(
    'PAYSHIELD_API_BASE_URL',
    defaultValue: '',
  );

  static String get apiBaseUrl {
    if (_envBaseUrl.isNotEmpty) {
      return _envBaseUrl;
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000';
    }
    return 'http://127.0.0.1:8000';
  }
}
