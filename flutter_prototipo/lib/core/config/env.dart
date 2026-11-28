import 'package:flutter/foundation.dart';

/// Configuración del cliente Flutter.
///
/// La URL se puede cambiar sin recompilar el código con:
///
/// `flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8000/api/`
class Env {
  const Env._();

  static const String _apiBaseUrlOverride =
      String.fromEnvironment('API_BASE_URL');

  /// URL base de la API, siempre terminada en `/`.
  static String get apiBaseUrl {
    final url = _apiBaseUrlOverride.isNotEmpty
        ? _apiBaseUrlOverride
        : _defaultApiBaseUrl;
    return url.endsWith('/') ? url : '$url/';
  }

  static String get _defaultApiBaseUrl {
    if (kIsWeb) return 'http://127.0.0.1:8000/api/';
    if (defaultTargetPlatform == TargetPlatform.android) {
      // 10.0.2.2 es el host Windows visto desde el emulador Android.
      return 'http://10.0.2.2:8000/api/';
    }
    return 'http://127.0.0.1:8000/api/';
  }
}
