import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ticontrol_flutter/core/network/api_client.dart';
import 'package:ticontrol_flutter/core/network/auth_interceptor.dart';
import 'package:ticontrol_flutter/core/network/token_refresher.dart';
import 'package:ticontrol_flutter/core/storage/token_storage.dart';
import 'package:ticontrol_flutter/features/asignaciones/data/asignaciones_repository.dart';
import 'package:ticontrol_flutter/features/usuarios/data/usuarios_repository.dart';

void main() {
  test('un 401 definitivo después de refrescar limpia la sesión', () async {
    final storage = MemoryTokenStorage('anterior', 'refresh');
    var sesionesExpiradas = 0;
    final retryDio = Dio(BaseOptions(baseUrl: 'https://api.test/'))
      ..httpClientAdapter = _Adapter(
        (_) async => _respuesta(401, {'detail': 'Token inválido'}),
      );
    final dio = Dio(BaseOptions(baseUrl: 'https://api.test/'))
      ..httpClientAdapter = _Adapter(
        (_) async => _respuesta(401, {'detail': 'Token expirado'}),
      )
      ..interceptors.add(
        AuthInterceptor(
          storage: storage,
          refresher: _Refresher(),
          retryDio: retryDio,
          onSessionExpired: () => sesionesExpiradas++,
        ),
      );
    addTearDown(dio.close);
    addTearDown(retryDio.close);

    await expectLater(dio.get('equipos/'), throwsA(isA<DioException>()));

    expect(await storage.readAccessToken(), isNull);
    expect(await storage.readRefreshToken(), isNull);
    expect(sesionesExpiradas, 1);
  });

  test('Mis equipos consulta el endpoint personal con búsqueda', () async {
    RequestOptions? solicitud;
    final client = ApiClient(
      baseUrl: 'https://api.test/',
      tokenStorage: MemoryTokenStorage(),
    );
    client.dio.httpClientAdapter = _Adapter((options) async {
      solicitud = options;
      return _respuesta(200, [
        {
          'id': 4,
          'equipoCodigo': 'TI-001',
          'equipoDescripcion': 'Laptop Lenovo',
          'responsableId': 7,
          'responsableNombre': 'Ana Pérez',
          'responsableUsername': 'aperez',
          'responsableDetalle': 'Ana Pérez · @aperez',
          'fechaEntrega': '2026-01-10',
          'fechaPrevista': null,
          'fechaDevolucion': null,
        },
      ]);
    });
    addTearDown(client.close);

    final asignaciones = await AsignacionesRepository(client)
        .misEquipos(const MisEquiposConsulta(busqueda: ' TI-001 '));

    expect(solicitud?.path, 'mis-equipos/');
    expect(solicitud?.queryParameters['search'], 'TI-001');
    expect(solicitud?.queryParameters['page'], 1);
    expect(solicitud?.queryParameters['pageSize'], 20);
    expect(asignaciones.results.single.equipoCodigo, 'TI-001');
    expect(asignaciones.results.single.activa, isTrue);
  });

  test('los responsables se filtran por rol en el servidor', () async {
    RequestOptions? solicitud;
    final client = ApiClient(
      baseUrl: 'https://api.test/',
      tokenStorage: MemoryTokenStorage(),
    );
    client.dio.httpClientAdapter = _Adapter((options) async {
      solicitud = options;
      return _respuesta(200, [
        {
          'id': 7,
          'username': 'aperez',
          'nombre': 'Ana Pérez',
          'rol': 'SOLICITANTE',
          'activo': true,
          'facultadId': 1,
        },
      ]);
    });
    addTearDown(client.close);

    final usuarios = await UsuariosRepository(client)
        .listar(const UsuariosConsulta(rol: 'SOLICITANTE', pagina: 2));

    expect(solicitud?.path, 'usuarios/');
    expect(solicitud?.queryParameters['rol'], 'SOLICITANTE');
    expect(solicitud?.queryParameters['page'], 2);
    expect(usuarios.results.single.esSolicitante, isTrue);
  });
}

class _Refresher implements TokenRefresher {
  @override
  Future<TokenPair> refresh(String refreshToken) async {
    return const TokenPair(access: 'nuevo', refresh: 'rotado');
  }
}

class _Adapter implements HttpClientAdapter {
  _Adapter(this.responder);

  final FutureOr<ResponseBody> Function(RequestOptions) responder;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return responder(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _respuesta(int status, Object data) {
  return ResponseBody.fromString(
    jsonEncode(data),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}
