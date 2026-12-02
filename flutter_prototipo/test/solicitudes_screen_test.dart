import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ticontrol_flutter/core/network/api_client.dart';
import 'package:ticontrol_flutter/core/network/api_response.dart';
import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/core/storage/token_storage.dart';
import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/features/auth/domain/auth_state.dart';
import 'package:ticontrol_flutter/features/auth/presentation/auth_controller.dart';
import 'package:ticontrol_flutter/features/equipos/data/equipos_repository.dart';
import 'package:ticontrol_flutter/features/solicitudes/data/solicitudes_repository.dart';
import 'package:ticontrol_flutter/features/solicitudes/presentation/solicitud_detalle_screen.dart';
import 'package:ticontrol_flutter/features/solicitudes/presentation/solicitudes_screen.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';

void main() {
  final solicitud = SolicitudMantenimiento(
    id: 9,
    equipoCodigo: 'TI-001',
    solicitante: 'prueba',
    solicitanteNombre: 'Usuario de Prueba',
    descripcion: 'No enciende',
    prioridad: PrioridadSolicitud.alta,
    facultadId: 3,
    facultadNombre: 'Facultad de Prueba',
    creadoEn: '28/11/2026',
  );

  testWidgets('abre el detalle desde una solicitud paginada', (tester) async {
    final router = GoRouter(
      initialLocation: '/solicitudes',
      routes: [
        GoRoute(
          path: '/solicitudes',
          builder: (context, state) =>
              const Scaffold(body: SolicitudesScreen()),
        ),
        GoRoute(
          path: '/solicitud/:id',
          builder: (context, state) => SolicitudDetalleScreen(
            id: int.parse(state.pathParameters['id']!),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(
            () => _AuthFalso(AuthState.authenticated(_usuarioSolicitante())),
          ),
          solicitudesProvider(
            const SolicitudesConsulta(),
          ).overrideWith((ref) async => Pagina(count: 1, results: [solicitud])),
          solicitudDetalleProvider(9).overrideWith((ref) async => solicitud),
        ],
        child: MaterialApp.router(
          theme: buildTemaOscuro(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('#9 · TI-001'), findsOneWidget);
    await tester.tap(find.textContaining('#9 · TI-001'));
    await tester.pumpAndSettle();

    expect(find.text('Solicitud #9'), findsOneWidget);
    expect(find.text('No enciende'), findsOneWidget);
    expect(find.text('Facultad de Prueba'), findsOneWidget);
  });

  testWidgets('registra una solicitud y conserva el flujo del solicitante', (
    tester,
  ) async {
    RequestOptions? peticionCreada;
    final client = ApiClient(
      baseUrl: 'https://api.test/',
      tokenStorage: MemoryTokenStorage(),
    );
    client.dio.httpClientAdapter = _Adapter((options) async {
      if (options.method == 'POST') {
        peticionCreada = options;
        return _respuesta(_solicitudJson(), status: 201);
      }
      return _respuesta({
        'count': 0,
        'next': null,
        'previous': null,
        'results': [],
      });
    });
    addTearDown(client.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(
            () => _AuthFalso(AuthState.authenticated(_usuarioSolicitante())),
          ),
          solicitudesRepositoryProvider.overrideWithValue(
            SolicitudesRepository(client),
          ),
          equiposProvider.overrideWith(
            (ref, consulta) async => Pagina(
              count: 1,
              results: [
                Equipo(
                  codigo: 'TI-001',
                  tipo: 'Laptop',
                  marca: 'Lenovo',
                  modelo: 'ThinkPad',
                  serie: 'SERIE-1',
                  fechaAdquisicion: '01/01/2026',
                  estado: EstadoEquipo.operativo,
                  ubicacion: 'Oficina',
                  facultadId: 3,
                  facultadNombre: 'Facultad de Prueba',
                ),
              ],
            ),
          ),
        ],
        child: MaterialApp(
          theme: buildTemaOscuro(),
          home: const Scaffold(body: SolicitudesScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Nueva solicitud'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('TI-001 · Laptop Lenovo ThinkPad'));
    await tester.enterText(
      find.byType(TextField).last,
      'El equipo no enciende desde esta mañana.',
    );
    await tester.tap(find.text('Registrar solicitud'));
    await tester.pumpAndSettle();

    expect(peticionCreada?.path, 'solicitudes/');
    expect(peticionCreada?.data, {
      'equipoCodigo': 'TI-001',
      'descripcion': 'El equipo no enciende desde esta mañana.',
      'prioridad': 'MEDIA',
    });
    expect(find.text('Solicitud registrada correctamente.'), findsOneWidget);
  });
}

UsuarioApp _usuarioSolicitante() => UsuarioApp(
  id: 7,
  username: 'prueba',
  nombre: 'Usuario de Prueba',
  rol: RolUsuario.solicitante,
  facultadId: 3,
  facultadNombre: 'Facultad de Prueba',
);

Map<String, dynamic> _solicitudJson() => {
  'id': 10,
  'equipoCodigo': 'TI-001',
  'equipoDescripcion': 'Laptop Lenovo ThinkPad',
  'facultadId': 3,
  'facultadNombre': 'Facultad de Prueba',
  'solicitante': 'prueba',
  'solicitanteNombre': 'Usuario de Prueba',
  'descripcion': 'El equipo no enciende desde esta mañana.',
  'prioridadCodigo': 'MEDIA',
  'estadoCodigo': 'PENDIENTE',
  'tecnicoAsignado': null,
  'tecnicoAsignadoNombre': '',
  'mantenimientoId': null,
  'creadoEn': '2026-11-28T10:00:00Z',
  'actualizadoEn': '2026-11-28T10:00:00Z',
};

class _AuthFalso extends AuthController {
  _AuthFalso(this._estado);

  final AuthState _estado;

  @override
  AuthState build() => _estado;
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

ResponseBody _respuesta(Object data, {int status = 200}) {
  return ResponseBody.fromString(
    jsonEncode(data),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}
