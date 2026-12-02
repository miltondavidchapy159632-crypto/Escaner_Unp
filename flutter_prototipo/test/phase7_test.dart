import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ticontrol_flutter/core/config/env.dart';
import 'package:ticontrol_flutter/core/network/api_client.dart';
import 'package:ticontrol_flutter/core/network/api_exception.dart';
import 'package:ticontrol_flutter/core/network/auth_interceptor.dart';
import 'package:ticontrol_flutter/core/network/token_refresher.dart';
import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/core/storage/token_storage.dart';
import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/features/auth/data/auth_repository.dart';
import 'package:ticontrol_flutter/features/auth/domain/auth_state.dart';
import 'package:ticontrol_flutter/features/auth/presentation/auth_controller.dart';
import 'package:ticontrol_flutter/features/dashboard/data/dashboard_repository.dart';
import 'package:ticontrol_flutter/features/escaner/presentation/escaner_screen.dart';
import 'package:ticontrol_flutter/features/perfil/data/perfil_repository.dart';
import 'package:ticontrol_flutter/features/perfil/presentation/perfil_form_dialog.dart';
import 'package:ticontrol_flutter/features/shell/presentation/home_shell.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';

void main() {
  group('sesión y red', () {
    test('dos refresh concurrentes comparten una única llamada', () async {
      final storage = MemoryTokenStorage('vencido', 'refresh-inicial');
      final refresher = _RefresherLento();
      final interceptor = AuthInterceptor(
        storage: storage,
        refresher: refresher,
        retryDio: Dio(BaseOptions(baseUrl: 'https://api.test/')),
      );

      final primera = interceptor.refreshAccessToken();
      final segunda = interceptor.refreshAccessToken();
      expect(identical(primera, segunda), isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(refresher.llamadas, 1);
      refresher.salida.complete(
        const TokenPair(access: 'nuevo-access', refresh: 'refresh-rotado'),
      );

      expect(await primera, 'nuevo-access');
      expect(await segunda, 'nuevo-access');
      expect(await storage.readRefreshToken(), 'refresh-rotado');
    });

    test('un 401 se reintenta una vez con el token renovado', () async {
      final storage = MemoryTokenStorage('vencido', 'refresh-inicial');
      String? autorizacionReintento;
      final retry = Dio(BaseOptions(baseUrl: 'https://api.test/'))
        ..httpClientAdapter = _Adaptador((opciones) async {
          autorizacionReintento = opciones.headers['Authorization'] as String?;
          return _respuesta(200, {'ok': true});
        });
      final dio = Dio(BaseOptions(baseUrl: 'https://api.test/'))
        ..httpClientAdapter = _Adaptador(
          (_) async => _respuesta(401, {'detail': 'expirado'}),
        )
        ..interceptors.add(
          AuthInterceptor(
            storage: storage,
            refresher: _RefresherInmediato(),
            retryDio: retry,
          ),
        );
      addTearDown(() async {
        dio.close(force: true);
        retry.close(force: true);
      });

      final respuesta = await dio.get<dynamic>('equipos/');

      expect(respuesta.data, {'ok': true});
      expect(autorizacionReintento, 'Bearer nuevo-access');
    });

    test('un refresh revocado limpia tokens y avisa una sola vez', () async {
      final storage = MemoryTokenStorage('vencido', 'revocado');
      var expiraciones = 0;
      final dio = Dio(BaseOptions(baseUrl: 'https://api.test/'))
        ..httpClientAdapter = _Adaptador(
          (_) async => _respuesta(401, {'detail': 'expirado'}),
        )
        ..interceptors.add(
          AuthInterceptor(
            storage: storage,
            refresher: _RefresherError(),
            retryDio: Dio(BaseOptions(baseUrl: 'https://api.test/')),
            onSessionExpired: () => expiraciones++,
          ),
        );
      addTearDown(dio.close);

      await expectLater(dio.get('equipos/'), throwsA(isA<DioException>()));
      expect(await storage.readAccessToken(), isNull);
      expect(await storage.readRefreshToken(), isNull);
      expect(expiraciones, 1);
    });

    test('el refresh sin refresh token no llama al servidor', () async {
      final storage = MemoryTokenStorage('vencido');
      final refresher = _RefresherLento();
      final dio = Dio(BaseOptions(baseUrl: 'https://api.test/'));
      final interceptor = AuthInterceptor(
        storage: storage,
        refresher: refresher,
        retryDio: dio,
      );
      addTearDown(dio.close);

      expect(await interceptor.refreshAccessToken(), isNull);
      expect(refresher.llamadas, 0);
      expect(await storage.readAccessToken(), isNull);
    });

    for (final entrada in {
      'usuario': 'jperez',
      'correo': 'juan.perez@ticontrol.local',
    }.entries) {
      test('login conserva el identificador por ${entrada.key}', () async {
        Map<String, dynamic>? login;
        final client = ApiClient(
          baseUrl: 'https://api.test/',
          tokenStorage: MemoryTokenStorage(),
        );
        client.dio.httpClientAdapter = _Adaptador((opciones) async {
          if (opciones.path == 'auth/token/') {
            login = Map<String, dynamic>.from(opciones.data as Map);
            return _respuesta(200, {'access': 'access', 'refresh': 'refresh'});
          }
          return _respuesta(200, {
            'user': {
              'id': 1,
              'username': 'jperez',
              'nombre': 'Juan Pérez',
              'rol': 'SOLICITANTE',
            },
          });
        });
        addTearDown(client.close);

        final usuario = await AuthRepository(
          client,
          MemoryTokenStorage(),
        ).login(username: ' ${entrada.value} ', password: 'clave');

        expect(login, {'username': entrada.value, 'password': 'clave'});
        expect(usuario.username, 'jperez');
        expect(usuario.rol, RolUsuario.solicitante);
      });
    }

    test('los errores HTTP exponen detail y los de campo son legibles', () {
      final options = RequestOptions(path: 'equipos/');
      expect(
        ApiException.fromDio(
          DioException(
            requestOptions: options,
            response: Response(
              requestOptions: options,
              statusCode: 409,
              data: {'detail': 'Ya existe una asignación activa.'},
            ),
          ),
        ).message,
        'Ya existe una asignación activa.',
      );
      expect(
        ApiException.fromDio(
          DioException(
            requestOptions: options,
            response: Response(
              requestOptions: options,
              statusCode: 400,
              data: {
                'facultad': ['La facultad es obligatoria.'],
              },
            ),
          ),
        ).message,
        'La facultad es obligatoria.',
      );
      expect(
        ApiException.fromDio(
          DioException(
            type: DioExceptionType.connectionError,
            requestOptions: options,
          ),
        ).message,
        contains('No se pudo conectar'),
      );
      expect(
        ApiException.fromDio(
          DioException(
            type: DioExceptionType.receiveTimeout,
            requestOptions: options,
          ),
        ).message,
        contains('tardó demasiado'),
      );
    });
  });

  test(
    'las estadísticas del solicitante no inventan secciones ausentes',
    () async {
      RequestOptions? peticion;
      final client = ApiClient(
        baseUrl: 'https://api.test/',
        tokenStorage: MemoryTokenStorage(),
      );
      client.dio.httpClientAdapter = _Adaptador((opciones) async {
        peticion = opciones;
        return _respuesta(200, {
          'alcance': 'solicitante',
          'equiposAsignados': 2,
          'inventario': {
            'total': 10,
            'operativos': 8,
            'enMantenimiento': 2,
            'porcentajeOperativo': 80,
            'porTipo': [
              {'tipo': 'LAPTOP', 'total': 6},
              {'tipo': 'DESKTOP', 'total': 4},
            ],
          },
          'solicitudes': {'pendientes': 1, 'total': 3},
        });
      });
      addTearDown(client.close);

      final datos = await DashboardRepository(client).obtener();

      expect(peticion?.path, 'estadisticas/');
      expect(datos.alcance, 'solicitante');
      expect(datos.equipos, 10);
      expect(datos.reparacion, 2);
      expect(datos.equiposAsignados, 2);
      expect(datos.porTipo, {'LAPTOP': 6, 'DESKTOP': 4});
      expect(datos.intervenciones, 0);
      expect(datos.usuariosTotal, 0);
    },
  );

  group('roles y formularios', () {
    for (final rol in RolUsuario.values) {
      testWidgets('el menú de ${rol.codigo} coincide con sus rutas', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(1400, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final router = GoRouter(
          initialLocation: '/panel/dashboard',
          routes: [
            GoRoute(
              path: '/panel/dashboard',
              builder: (context, state) =>
                  const Scaffold(body: HomeShell(child: SizedBox.expand())),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authControllerProvider.overrideWith(
                () => _AuthFalso(
                  AuthState.authenticated(
                    UsuarioApp(
                      username: rol.codigo,
                      nombre: 'Prueba',
                      rol: rol,
                    ),
                  ),
                ),
              ),
            ],
            child: MaterialApp.router(
              theme: buildTemaOscuro(),
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        for (final etiqueta in [
          'Panel',
          'Equipos',
          'Solicitudes',
          'Escáner',
          'Mi perfil',
        ]) {
          expect(find.text(etiqueta), findsOneWidget);
        }
        expect(
          find.text('Usuarios'),
          rol == RolUsuario.admin ? findsOneWidget : findsNothing,
        );
        expect(
          find.text('Mantenimiento'),
          rol == RolUsuario.solicitante ? findsNothing : findsOneWidget,
        );
        expect(
          find.text('Mis equipos'),
          rol == RolUsuario.solicitante ? findsOneWidget : findsNothing,
        );
      });
    }

    testWidgets('un conflicto del perfil conserva el texto escrito', (
      tester,
    ) async {
      final cliente = ApiClient(
        baseUrl: 'https://api.test/',
        tokenStorage: MemoryTokenStorage(),
      );
      addTearDown(cliente.close);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            perfilRepositoryProvider.overrideWithValue(
              _PerfilConflicto(cliente),
            ),
          ],
          child: MaterialApp(
            theme: buildTemaOscuro(),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => PerfilFormDialog(
                      usuario: UsuarioApp(
                        username: 'jperez',
                        nombre: 'Juan Pérez',
                        email: 'juan@ticontrol.local',
                        rol: RolUsuario.solicitante,
                      ),
                    ),
                  ),
                  child: const Text('Editar'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Editar'));
      await tester.pumpAndSettle();
      final campos = find.byType(TextFormField);
      await tester.enterText(campos.at(0), 'Juan Alberto');
      await tester.enterText(campos.at(1), 'Pérez López');
      await tester.enterText(campos.at(2), 'juan.alberto@ticontrol.local');
      await tester.tap(find.text('Guardar cambios'));
      await tester.pumpAndSettle();

      expect(
        tester.widget<TextFormField>(campos.at(0)).controller!.text,
        'Juan Alberto',
      );
      expect(
        tester.widget<TextFormField>(campos.at(2)).controller!.text,
        'juan.alberto@ticontrol.local',
      );
      expect(find.text('Los datos cambiaron en otra sesión.'), findsOneWidget);
    });

    testWidgets('el perfil exige un correo con formato mínimo válido', (
      tester,
    ) async {
      final usuario = UsuarioApp(
        username: 'jperez',
        nombre: 'Juan Pérez',
        rol: RolUsuario.solicitante,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTemaOscuro(),
          home: Scaffold(body: PerfilFormDialog(usuario: usuario)),
        ),
      );
      final campos = find.byType(TextFormField);
      await tester.enterText(campos.at(0), '   ');
      await tester.enterText(campos.at(2), 'correo-invalido');
      await tester.tap(find.text('Guardar cambios'));
      await tester.pumpAndSettle();

      expect(find.text('Ingrese sus nombres.'), findsOneWidget);
      expect(find.text('Ingrese un correo válido.'), findsOneWidget);
    });

    testWidgets('la contraseña rechaza confirmaciones distintas', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTemaOscuro(),
          home: const Scaffold(body: PasswordFormDialog()),
        ),
      );
      final campos = find.byType(TextFormField);
      await tester.enterText(campos.at(0), 'ClaveActual-2026');
      await tester.enterText(campos.at(1), 'ClaveNueva-2026');
      await tester.enterText(campos.at(2), 'OtraClave-2026');
      await tester.tap(find.widgetWithText(FilledButton, 'Cambiar contraseña'));
      await tester.pumpAndSettle();

      expect(
        find.text('La nueva contraseña y su confirmación no coinciden.'),
        findsOneWidget,
      );
      expect(
        tester.widget<TextFormField>(campos.at(1)).controller!.text,
        'ClaveNueva-2026',
      );
    });
  });

  test('el escáner normaliza, suprime duplicados y acepta códigos nuevos', () {
    expect(normalizarCodigoEscaner('  ti-lap-001\n'), 'TI-LAP-001');
    final lecturas = <String, DateTime>{};
    final ahora = DateTime(2026, 11, 29, 10);
    expect(debeProcesarLectura(lecturas, 'TI-001', ahora), isTrue);
    expect(
      debeProcesarLectura(
        lecturas,
        'TI-001',
        ahora.add(const Duration(seconds: 1)),
      ),
      isFalse,
    );
    expect(
      debeProcesarLectura(
        lecturas,
        'TI-001',
        ahora.add(const Duration(seconds: 2)),
      ),
      isTrue,
    );
    expect(debeProcesarLectura(lecturas, 'TI-002', ahora), isTrue);
  });

  test('la configuración mantiene la sincronización de 10 segundos', () {
    expect(Env.autoRefreshInterval, const Duration(seconds: 10));
  });
}

class _RefresherLento implements TokenRefresher {
  final salida = Completer<TokenPair>();
  int llamadas = 0;

  @override
  Future<TokenPair> refresh(String refreshToken) {
    llamadas++;
    return salida.future;
  }
}

class _RefresherInmediato implements TokenRefresher {
  @override
  Future<TokenPair> refresh(String refreshToken) async =>
      const TokenPair(access: 'nuevo-access', refresh: 'refresh-rotado');
}

class _RefresherError implements TokenRefresher {
  @override
  Future<TokenPair> refresh(String refreshToken) => Future<TokenPair>.error(
    ApiException('Refresh revocado.', statusCode: 401),
  );
}

class _PerfilConflicto extends PerfilRepository {
  _PerfilConflicto(super.api);

  @override
  Future<UsuarioApp> actualizar({
    required String nombres,
    required String apellidos,
    required String email,
  }) {
    return Future<UsuarioApp>.error(
      ApiException('Los datos cambiaron en otra sesión.', statusCode: 409),
    );
  }
}

class _AuthFalso extends AuthController {
  _AuthFalso(this.estado);

  final AuthState estado;

  @override
  AuthState build() => estado;
}

class _Adaptador implements HttpClientAdapter {
  _Adaptador(this.responder);

  final FutureOr<ResponseBody> Function(RequestOptions) responder;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => responder(options);

  @override
  void close({bool force = false}) {}
}

ResponseBody _respuesta(int estado, Object datos) => ResponseBody.fromString(
  jsonEncode(datos),
  estado,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);
