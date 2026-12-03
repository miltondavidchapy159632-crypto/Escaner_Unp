import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'env.dart';
import 'server_discovery.dart';

/// Guarda la URL de la API elegida por el usuario.
///
/// La URL compilada con `API_BASE_URL` es solo el valor inicial. Si la red
/// local cambia, el usuario puede actualizar esta dirección desde la app sin
/// recompilar el APK.
abstract interface class ServerConfigStorage {
  Future<String?> readBaseUrl();
  Future<void> writeBaseUrl(String? baseUrl);
}

class SecureServerConfigStorage implements ServerConfigStorage {
  SecureServerConfigStorage({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const _baseUrlKey = 'ticontrol.api_base_url';

  @override
  Future<String?> readBaseUrl() => _storage.read(key: _baseUrlKey);

  @override
  Future<void> writeBaseUrl(String? baseUrl) async {
    if (baseUrl == null || baseUrl.isEmpty) {
      await _storage.delete(key: _baseUrlKey);
      return;
    }
    await _storage.write(key: _baseUrlKey, value: baseUrl);
  }
}

class MemoryServerConfigStorage implements ServerConfigStorage {
  MemoryServerConfigStorage([this._baseUrl]);

  String? _baseUrl;

  @override
  Future<String?> readBaseUrl() async => _baseUrl;

  @override
  Future<void> writeBaseUrl(String? baseUrl) async {
    _baseUrl = baseUrl;
  }
}

/// Normaliza lo que escribe el usuario y garantiza que termine en `/api/`.
///
/// Acepta tanto `192.168.100.10:8010` como
/// `http://192.168.100.10:8010/api/`.
String normalizeApiBaseUrl(String input) {
  var value = input.trim();
  if (value.isEmpty) {
    throw const FormatException('Escribe la dirección del servidor.');
  }
  if (!value.contains('://')) {
    value = 'http://$value';
  }

  final uri = Uri.tryParse(value);
  if (uri == null || uri.host.isEmpty) {
    throw const FormatException(
      'La dirección no es válida. Ejemplo: http://192.168.100.10:8010/api/',
    );
  }
  if (uri.scheme != 'http' && uri.scheme != 'https') {
    throw const FormatException('El servidor debe usar http o https.');
  }
  if (uri.userInfo.isNotEmpty) {
    throw const FormatException(
      'La dirección no debe incluir usuario ni clave.',
    );
  }
  if (uri.hasQuery || uri.hasFragment) {
    throw const FormatException(
      'La dirección no debe incluir parámetros ni fragmentos.',
    );
  }
  if (Env.isProduction && uri.scheme != 'https') {
    throw const FormatException('En producción el servidor debe usar HTTPS.');
  }

  var path = uri.path;
  while (path.endsWith('/')) {
    path = path.substring(0, path.length - 1);
  }
  if (!path.endsWith('/api')) {
    path = path.isEmpty ? '/api' : '$path/api';
  }

  return uri.replace(path: '$path/').toString();
}

class ServerConfigState {
  const ServerConfigState({required this.baseUrl, this.customBaseUrl});

  final String baseUrl;
  final String? customBaseUrl;

  bool get hasCustomUrl => customBaseUrl != null;
}

/// Mantiene la URL activa y la persiste para los próximos arranques.
class ServerConfigController extends Notifier<ServerConfigState> {
  @override
  ServerConfigState build() => ServerConfigState(baseUrl: Env.apiBaseUrl);

  Future<void> load() async {
    try {
      final saved = await ref.read(serverConfigStorageProvider).readBaseUrl();
      if (saved == null || saved.trim().isEmpty) return;
      final normalized = normalizeApiBaseUrl(saved);
      state = ServerConfigState(baseUrl: normalized, customBaseUrl: normalized);
    } catch (_) {
      // Un valor antiguo o inválido no debe impedir que la app arranque.
    }
  }

  /// Si la URL local guardada dejó de responder, busca el servidor en la red.
  ///
  /// Se usa al arrancar para que un cambio de IP no obligue a recompilar ni a
  /// escribir la dirección manualmente. En producción no se hace descubrimiento
  /// porque el servidor debe ser una URL HTTPS estable.
  Future<void> autoDiscoverIfNeeded() async {
    if (kIsWeb || Env.isProduction) return;

    final current = state.baseUrl;
    final uri = Uri.tryParse(current);
    if (uri == null || uri.host.isEmpty || !_isPrivateHost(uri.host)) return;

    final port = uri.hasPort ? uri.port : (uri.scheme == 'https' ? 443 : 80);
    try {
      final discovery = ServerDiscovery(port: port);
      if (await discovery.isReachable(current)) return;

      final ports = <int>[if (port != 8010) 8010, port];
      for (final candidatePort in ports) {
        final found = await ServerDiscovery(port: candidatePort).discover();
        if (found == null) continue;

        state = ServerConfigState(baseUrl: found, customBaseUrl: found);
        try {
          await ref.read(serverConfigStorageProvider).writeBaseUrl(found);
        } catch (_) {
          // La URL encontrada sigue activa en esta sesión aunque no se persista.
        }
        return;
      }
    } catch (_) {
      // Sin red local o sin permisos: se conserva la URL actual.
    }
  }

  Future<void> save(String input) async {
    final normalized = normalizeApiBaseUrl(input);
    await ref.read(serverConfigStorageProvider).writeBaseUrl(normalized);
    state = ServerConfigState(baseUrl: normalized, customBaseUrl: normalized);
  }

  Future<void> reset() async {
    await ref.read(serverConfigStorageProvider).writeBaseUrl(null);
    state = ServerConfigState(baseUrl: Env.apiBaseUrl);
  }
}

final serverConfigStorageProvider = Provider<ServerConfigStorage>(
  (ref) => SecureServerConfigStorage(),
);

final serverConfigProvider =
    NotifierProvider<ServerConfigController, ServerConfigState>(
      ServerConfigController.new,
    );

bool _isPrivateHost(String host) {
  final parts = host.split('.').map(int.tryParse).toList();
  if (parts.length != 4 || parts.any((part) => part == null)) return false;
  final first = parts[0]!;
  final second = parts[1]!;
  if (first == 10) return true;
  if (first == 192 && second == 168) return true;
  if (first == 172 && second >= 16 && second <= 31) return true;
  return false;
}

/// Texto corto para mostrar la dirección activa en la interfaz.
String visibleServer(String baseUrl) {
  final uri = Uri.tryParse(baseUrl);
  if (uri == null || uri.host.isEmpty) return baseUrl;
  final authority = uri.hasPort ? '${uri.host}:${uri.port}' : uri.host;
  return '$authority${uri.path}';
}
