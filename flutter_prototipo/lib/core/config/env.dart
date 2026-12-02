import 'package:flutter/foundation.dart';

/// Configuración del cliente Flutter.
///
/// Ejemplos:
/// `flutter run --dart-define=APP_ENV=demo`
/// `flutter build web --dart-define=APP_ENV=prod --dart-define=API_BASE_URL=https://api.example.com/api/`
class Env {
  const Env._();

  static const String _appEnvironment = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'demo',
  );
  static const String _apiBaseUrlOverride = String.fromEnvironment(
    'API_BASE_URL',
  );
  static const int _refreshSeconds = int.fromEnvironment(
    'AUTO_REFRESH_SECONDS',
    defaultValue: 10,
  );

  static String get environment => _appEnvironment;
  static bool get isProduction => _appEnvironment == 'prod';

  static bool get webEsSeguro {
    if (!kIsWeb) return true;
    final uri = Uri.base;
    return uri.scheme == 'https' ||
        uri.host == 'localhost' ||
        uri.host == '127.0.0.1' ||
        uri.host == '[::1]';
  }

  static Duration get autoRefreshInterval {
    if (_refreshSeconds <= 0) {
      throw StateError('AUTO_REFRESH_SECONDS debe ser mayor que cero.');
    }
    return const Duration(seconds: _refreshSeconds);
  }

  /// URL base de la API, siempre terminada en `/`.
  static String get apiBaseUrl {
    final url = _apiBaseUrlOverride.isNotEmpty
        ? _apiBaseUrlOverride
        : _defaultApiBaseUrl;
    final uri = Uri.tryParse(url);
    if (uri == null || uri.host.isEmpty) {
      throw StateError('API_BASE_URL no es una URL válida: $url');
    }
    if (isProduction && uri.scheme != 'https') {
      throw StateError('La API de producción debe usar HTTPS.');
    }
    return url.endsWith('/') ? url : '$url/';
  }

  static String get _defaultApiBaseUrl {
    final port = switch (_appEnvironment) {
      'dev' => 8000,
      'demo' => 8010,
      'prod' => throw StateError('Define API_BASE_URL cuando APP_ENV=prod.'),
      _ => throw StateError('APP_ENV debe ser dev, demo o prod.'),
    };
    final host = defaultTargetPlatform == TargetPlatform.android && !kIsWeb
        ? '10.0.2.2'
        : '127.0.0.1';
    return 'http://$host:$port/api/';
  }
}
