import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ticontrol_flutter/core/network/api_client.dart';
import 'package:ticontrol_flutter/core/storage/token_storage.dart';
import 'package:ticontrol_flutter/features/solicitudes/data/solicitudes_repository.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';

void main() {
  test('listar solicitudes envía paginación y filtros del servidor', () async {
    RequestOptions? solicitud;
    final client = _cliente((options) async {
      solicitud = options;
      return _respuesta({
        'count': 24,
        'next': 'https://api.test/api/solicitudes/?page=4',
        'previous': 'https://api.test/api/solicitudes/?page=2',
        'results': [_solicitudJson()],
      });
    });

    final pagina = await SolicitudesRepository(client).listar(
      const SolicitudesConsulta(
        busqueda: ' TI-001 ',
        estado: EstadoSolicitud.pendiente,
        prioridad: PrioridadSolicitud.alta,
        pagina: 3,
        tamanoPagina: 5,
      ),
    );

    expect(solicitud?.path, 'solicitudes/');
    expect(solicitud?.queryParameters['search'], 'TI-001');
    expect(solicitud?.queryParameters['estado'], 'PENDIENTE');
    expect(solicitud?.queryParameters['prioridad'], 'ALTA');
    expect(solicitud?.queryParameters['page'], 3);
    expect(solicitud?.queryParameters['pageSize'], 5);
    expect(pagina.count, 24);
    expect(pagina.results.single.facultadId, 3);
    expect(pagina.tieneAnterior, isTrue);
    expect(pagina.tieneSiguiente, isTrue);
  });

  test('crear solicitud usa el contrato equipoCodigo y prioridad', () async {
    RequestOptions? peticion;
    final client = _cliente((options) async {
      peticion = options;
      return _respuesta(_solicitudJson(), status: 201);
    });

    final solicitud = await SolicitudesRepository(client).crear(
      equipoCodigo: 'TI-001',
      descripcion: 'No enciende',
      prioridad: PrioridadSolicitud.alta,
    );

    expect(peticion?.method, 'POST');
    expect(peticion?.data, {
      'equipoCodigo': 'TI-001',
      'descripcion': 'No enciende',
      'prioridad': 'ALTA',
    });
    expect(solicitud.id, 9);
    expect(solicitud.mantenimientoId, isNull);
    expect(solicitud.actualizadoEn, '28/11/2026');
  });

  test('detalle consulta la ruta individual de la solicitud', () async {
    RequestOptions? solicitud;
    final client = _cliente((options) async {
      solicitud = options;
      return _respuesta(_solicitudJson());
    });

    final detalle = await SolicitudesRepository(client).detalle(9);

    expect(solicitud?.method, 'GET');
    expect(solicitud?.path, 'solicitudes/9/');
    expect(detalle.equipoCodigo, 'TI-001');
  });
}

ApiClient _cliente(
  FutureOr<ResponseBody> Function(RequestOptions options) responder,
) {
  final client = ApiClient(
    baseUrl: 'https://api.test/',
    tokenStorage: MemoryTokenStorage(),
  );
  client.dio.httpClientAdapter = _Adapter(responder);
  addTearDown(client.close);
  return client;
}

Map<String, dynamic> _solicitudJson() => {
  'id': 9,
  'equipoCodigo': 'TI-001',
  'equipoDescripcion': 'Laptop Lenovo ThinkPad',
  'facultadId': 3,
  'facultadNombre': 'Facultad de Prueba',
  'solicitante': 'prueba',
  'solicitanteNombre': 'Usuario de Prueba',
  'descripcion': 'No enciende',
  'prioridadCodigo': 'ALTA',
  'estadoCodigo': 'PENDIENTE',
  'tecnicoAsignado': null,
  'tecnicoAsignadoNombre': '',
  'mantenimientoId': null,
  'creadoEn': '2026-11-28T10:00:00Z',
  'actualizadoEn': '2026-11-28T10:05:00Z',
};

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
