import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticontrol_flutter/core/network/api_client.dart';
import 'package:ticontrol_flutter/core/network/api_response.dart';
import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';

class SolicitudesConsulta extends ConsultaLista {
  const SolicitudesConsulta({
    super.busqueda,
    super.pagina,
    super.tamanoPagina,
    this.estado,
    this.prioridad,
    this.tecnico,
    this.facultadId,
  });

  final EstadoSolicitud? estado;
  final PrioridadSolicitud? prioridad;
  final String? tecnico;
  final int? facultadId;

  @override
  bool operator ==(Object other) {
    return other is SolicitudesConsulta &&
        other.busqueda == busqueda &&
        other.pagina == pagina &&
        other.tamanoPagina == tamanoPagina &&
        other.estado == estado &&
        other.prioridad == prioridad &&
        other.tecnico == tecnico &&
        other.facultadId == facultadId;
  }

  @override
  int get hashCode => Object.hash(
    busqueda,
    pagina,
    tamanoPagina,
    estado,
    prioridad,
    tecnico,
    facultadId,
  );
}

class SolicitudesRepository {
  SolicitudesRepository(this._api);

  final ApiClient _api;

  Future<Pagina<SolicitudMantenimiento>> listar(
    SolicitudesConsulta consulta,
  ) async {
    final response = await _api.dio.get<dynamic>(
      'solicitudes/',
      queryParameters: {
        'page': consulta.pagina,
        'pageSize': consulta.tamanoPagina,
        if (consulta.busqueda.trim().isNotEmpty)
          'search': consulta.busqueda.trim(),
        if (consulta.estado != null) 'estado': consulta.estado!.codigo,
        if (consulta.prioridad != null) 'prioridad': consulta.prioridad!.codigo,
        if (consulta.tecnico != null && consulta.tecnico!.isNotEmpty)
          'tecnico': consulta.tecnico,
        if (consulta.facultadId != null) 'facultad': consulta.facultadId,
      },
    );
    return Pagina.fromJson(response.data, SolicitudMantenimiento.fromJson);
  }

  Future<SolicitudMantenimiento> detalle(int id) async {
    final response = await _api.dio.get<dynamic>('solicitudes/$id/');
    return SolicitudMantenimiento.fromJson(mapaApi(response.data));
  }

  Future<SolicitudMantenimiento> crear({
    required String equipoCodigo,
    required String descripcion,
    PrioridadSolicitud prioridad = PrioridadSolicitud.media,
  }) async {
    final response = await _api.dio.post<dynamic>(
      'solicitudes/',
      data: {
        'equipoCodigo': equipoCodigo,
        'descripcion': descripcion,
        'prioridad': prioridad.codigo,
      },
    );
    return SolicitudMantenimiento.fromJson(mapaApi(response.data));
  }

  Future<SolicitudMantenimiento> actualizar(
    int id, {
    EstadoSolicitud? estado,
    String? tecnico,
    bool cambiarTecnico = false,
    PrioridadSolicitud? prioridad,
    int? mantenimientoId,
  }) async {
    final response = await _api.dio.patch<dynamic>(
      'solicitudes/$id/',
      data: {
        if (estado != null) 'estado': estado.codigo,
        if (cambiarTecnico) 'tecnicoAsignado': tecnico,
        if (prioridad != null) 'prioridad': prioridad.codigo,
        if (mantenimientoId != null) 'mantenimientoId': mantenimientoId,
      },
    );
    return SolicitudMantenimiento.fromJson(mapaApi(response.data));
  }
}

final solicitudesRepositoryProvider = Provider<SolicitudesRepository>((ref) {
  return SolicitudesRepository(ref.watch(apiClientProvider));
});

final solicitudesProvider = FutureProvider.autoDispose
    .family<Pagina<SolicitudMantenimiento>, SolicitudesConsulta>((
      ref,
      consulta,
    ) {
      return ref.watch(solicitudesRepositoryProvider).listar(consulta);
    });

final solicitudDetalleProvider = FutureProvider.autoDispose
    .family<SolicitudMantenimiento, int>((ref, id) {
      return ref.watch(solicitudesRepositoryProvider).detalle(id);
    });
