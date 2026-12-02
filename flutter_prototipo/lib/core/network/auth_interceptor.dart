import 'package:dio/dio.dart';

import '../storage/token_storage.dart';
import 'token_refresher.dart';

/// Adjunta el access token y renueva la sesión una sola vez aunque
/// varias peticiones reciban 401 al mismo tiempo.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({
    required this.storage,
    required this.refresher,
    required this.retryDio,
    this.onSessionExpired,
  });

  final TokenStorage storage;
  final TokenRefresher refresher;
  final Dio retryDio;
  void Function()? onSessionExpired;

  Future<String?>? _refreshInFlight;

  static bool _esRutaDeAutenticacion(String path) {
    return path.contains('auth/token/');
  }

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!_esRutaDeAutenticacion(options.path)) {
      final access = await storage.readAccessToken();
      if (access != null && access.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $access';
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final status = err.response?.statusCode;
    final options = err.requestOptions;
    final yaReintentado = options.extra['ticontrol_retried'] == true;

    if (status != 401 ||
        yaReintentado ||
        _esRutaDeAutenticacion(options.path)) {
      handler.next(err);
      return;
    }

    final access = await refreshAccessToken();
    if (access == null) {
      handler.next(err);
      return;
    }

    options.extra['ticontrol_retried'] = true;
    options.headers['Authorization'] = 'Bearer $access';

    try {
      final response = await retryDio.fetch<dynamic>(options);
      handler.resolve(response);
    } on DioException catch (retryError) {
      if (retryError.response?.statusCode == 401) {
        await _expirarSesion();
      }
      handler.next(retryError);
    }
  }

  /// Devuelve el nuevo access token o `null` si no hay refresh válido.
  ///
  /// El [Future] se comparte entre llamadas concurrentes (single-flight).
  Future<String?> refreshAccessToken() {
    final existente = _refreshInFlight;
    if (existente != null) return existente;

    late final Future<String?> tracked;
    tracked = _performRefresh().whenComplete(() {
      if (identical(_refreshInFlight, tracked)) _refreshInFlight = null;
    });
    _refreshInFlight = tracked;
    return tracked;
  }

  Future<String?> _performRefresh() async {
    final refresh = await storage.readRefreshToken();
    if (refresh == null || refresh.isEmpty) {
      await _expirarSesion();
      return null;
    }

    try {
      final pair = await refresher.refresh(refresh);
      await storage.writeTokens(access: pair.access, refresh: pair.refresh);
      return pair.access;
    } catch (_) {
      await _expirarSesion();
      return null;
    }
  }

  Future<void> _expirarSesion() async {
    await storage.clear();
    onSessionExpired?.call();
  }
}
