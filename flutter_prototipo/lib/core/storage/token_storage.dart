import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Almacenamiento de los tokens JWT del cliente.
abstract interface class TokenStorage {
  Future<String?> readAccessToken();
  Future<String?> readRefreshToken();
  Future<void> writeTokens({required String access, String? refresh});
  Future<void> clear();
}

/// Implementación persistente por plataforma.
///
/// Android usa el keystore, Windows el almacén de credenciales del sistema,
/// iOS/macOS Keychain y Web WebCrypto + localStorage.
class SecureTokenStorage implements TokenStorage {
  SecureTokenStorage({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const _accessKey = 'ticontrol.access_token';
  static const _refreshKey = 'ticontrol.refresh_token';

  @override
  Future<String?> readAccessToken() => _storage.read(key: _accessKey);

  @override
  Future<String?> readRefreshToken() => _storage.read(key: _refreshKey);

  @override
  Future<void> writeTokens({required String access, String? refresh}) async {
    await _storage.write(key: _accessKey, value: access);
    if (refresh != null && refresh.isNotEmpty) {
      await _storage.write(key: _refreshKey, value: refresh);
    }
  }

  @override
  Future<void> clear() async {
    await _storage.delete(key: _accessKey);
    await _storage.delete(key: _refreshKey);
  }
}

/// Implementación en memoria para pruebas y previsualizaciones sin disco.
class MemoryTokenStorage implements TokenStorage {
  MemoryTokenStorage({String? access, String? refresh})
      : _access = access,
        _refresh = refresh;

  String? _access;
  String? _refresh;

  @override
  Future<String?> readAccessToken() async => _access;

  @override
  Future<String?> readRefreshToken() async => _refresh;

  @override
  Future<void> writeTokens({required String access, String? refresh}) async {
    _access = access;
    if (refresh != null && refresh.isNotEmpty) _refresh = refresh;
  }

  @override
  Future<void> clear() async {
    _access = null;
    _refresh = null;
  }
}
