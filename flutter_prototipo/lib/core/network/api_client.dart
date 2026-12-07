import 'package:dio/dio.dart';

import '../storage/token_storage.dart';
import 'auth_interceptor.dart';
import 'client_info.dart';
import 'token_refresher.dart';

/// Cliente HTTP compartido por todos los repositorios.
class ApiClient {
  ApiClient({
    required String baseUrl,
    required TokenStorage tokenStorage,
    void Function()? onSessionExpired,
  }) {
    final baseOptions = BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 30),
      sendTimeout: const Duration(seconds: 15),
      headers: {'Accept': 'application/json', ...ClientInfo.headers},
      contentType: Headers.jsonContentType,
    );

    _refreshDio = Dio(baseOptions);
    _retryDio = Dio(baseOptions);
    dio = Dio(baseOptions);

    authInterceptor = AuthInterceptor(
      storage: tokenStorage,
      refresher: DioTokenRefresher(_refreshDio),
      retryDio: _retryDio,
      onSessionExpired: onSessionExpired,
    );
    dio.interceptors.add(authInterceptor);
  }

  late final Dio dio;
  late final Dio _refreshDio;
  late final Dio _retryDio;
  late final AuthInterceptor authInterceptor;

  /// Permite que la capa de autenticación reaccione a un refresh fallido.
  set onSessionExpired(void Function()? handler) {
    authInterceptor.onSessionExpired = handler;
  }

  void close() {
    dio.close(force: true);
    _refreshDio.close(force: true);
    _retryDio.close(force: true);
  }
}
