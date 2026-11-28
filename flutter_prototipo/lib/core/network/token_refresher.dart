import 'package:dio/dio.dart';

import 'api_exception.dart';

/// Par de tokens devuelto por el endpoint de refresh.
class TokenPair {
  const TokenPair({required this.access, this.refresh});

  final String access;
  final String? refresh;
}

/// Contrato mínimo para poder probar el interceptor sin red.
abstract interface class TokenRefresher {
  Future<TokenPair> refresh(String refreshToken);
}

/// Renueva el token contra `/api/auth/token/refresh/`.
class DioTokenRefresher implements TokenRefresher {
  DioTokenRefresher(this._dio);

  final Dio _dio;

  @override
  Future<TokenPair> refresh(String refreshToken) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        'auth/token/refresh/',
        data: {'refresh': refreshToken},
      );
      final data = response.data ?? const <String, dynamic>{};
      final access = data['access'] as String?;
      if (access == null || access.isEmpty) {
        throw ApiException('El servidor no devolvió un token de acceso.');
      }
      return TokenPair(access: access, refresh: data['refresh'] as String?);
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }
}
