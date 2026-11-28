import 'package:dio/dio.dart';

import 'package:ticontrol_flutter/core/network/api_client.dart';
import 'package:ticontrol_flutter/core/network/api_exception.dart';
import 'package:ticontrol_flutter/core/storage/token_storage.dart';
import 'package:ticontrol_flutter/features/auth/domain/auth_gateway.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';

/// Autenticación JWT para clientes Flutter.
///
/// La sesión web del backend usa cookies/CSRF; este repositorio usa
/// exclusivamente `/api/auth/token/` y no altera esa sesión.
class AuthRepository implements AuthGateway {
  AuthRepository({required ApiClient api, required TokenStorage storage})
      : _api = api,
        _storage = storage;

  final ApiClient _api;
  final TokenStorage _storage;

  @override
  void setSessionExpiredHandler(void Function()? handler) {
    _api.onSessionExpired = handler;
  }

  @override
  Future<UsuarioApp> login({
    required String username,
    required String password,
  }) async {
    await _storage.clear();

    try {
      final response = await _api.dio.post<dynamic>(
        'auth/token/',
        data: {'username': username, 'password': password},
      );
      final data = _mapa(response.data);
      final access = data['access'] as String?;
      final refresh = data['refresh'] as String?;

      if (access == null || access.isEmpty) {
        throw ApiException('El servidor no devolvió un token de acceso.');
      }

      await _storage.writeTokens(access: access, refresh: refresh);
      return await _me();
    } catch (error) {
      await _storage.clear();
      rethrow;
    }
  }

  @override
  Future<UsuarioApp?> restore() async {
    final access = await _storage.readAccessToken();
    if (access == null || access.isEmpty) {
      final refresh = await _storage.readRefreshToken();
      if (refresh == null || refresh.isEmpty) return null;
      final nuevo = await _api.authInterceptor.refreshAccessToken();
      if (nuevo == null) return null;
    }

    try {
      return await _me();
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        await _storage.clear();
        return null;
      }
      rethrow;
    }
  }

  @override
  Future<void> logout() async {
    final refresh = await _storage.readRefreshToken();
    try {
      if (refresh != null && refresh.isNotEmpty) {
        await _api.dio.post<dynamic>(
          'auth/token/blacklist/',
          data: {'refresh': refresh},
        );
      }
    } catch (_) {
      // Aunque el servidor no esté disponible, la sesión local debe cerrarse.
    } finally {
      await _storage.clear();
    }
  }

  Future<UsuarioApp> _me() async {
    final response = await _api.dio.get<dynamic>('auth/me/');
    final data = _mapa(response.data);
    final user = data['user'];
    if (user is! Map) {
      throw ApiException('El servidor devolvió una sesión inválida.');
    }
    return UsuarioApp.fromJson(Map<String, dynamic>.from(user));
  }

  static Map<String, dynamic> _mapa(Object? data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return const {};
  }
}

/// Convierte errores de Dio en mensajes seguros para la interfaz.
String mensajeDeError(Object error) {
  if (error is ApiException) return error.message;
  if (error is DioException) return ApiException.fromDio(error).message;
  return 'Ocurrió un error inesperado. Intente nuevamente.';
}
