import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticontrol_flutter/core/network/api_client.dart';
import 'package:ticontrol_flutter/core/network/api_response.dart';
import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';

class MisEquiposConsulta extends ConsultaLista {
  const MisEquiposConsulta({super.busqueda, super.pagina, super.tamanoPagina});

  @override
  bool operator ==(Object other) {
    return other is MisEquiposConsulta &&
        other.busqueda == busqueda &&
        other.pagina == pagina &&
        other.tamanoPagina == tamanoPagina;
  }

  @override
  int get hashCode => Object.hash(busqueda, pagina, tamanoPagina);
}

class AsignacionesConsulta extends ConsultaLista {
  const AsignacionesConsulta({
    super.busqueda,
    super.pagina,
    super.tamanoPagina,
    this.soloActivas = false,
    this.facultadId,
  });

  final bool soloActivas;
  final int? facultadId;

  @override
  bool operator ==(Object other) {
    return other is AsignacionesConsulta &&
        other.busqueda == busqueda &&
        other.pagina == pagina &&
        other.tamanoPagina == tamanoPagina &&
        other.soloActivas == soloActivas &&
        other.facultadId == facultadId;
  }

  @override
  int get hashCode =>
      Object.hash(busqueda, pagina, tamanoPagina, soloActivas, facultadId);
}

class AsignacionesRepository {
  AsignacionesRepository(this._api);

  final ApiClient _api;

  Future<Pagina<Asignacion>> listar(AsignacionesConsulta consulta) async {
    final response = await _api.dio.get<dynamic>(
      'asignaciones/',
      queryParameters: {
        'page': consulta.pagina,
        'pageSize': consulta.tamanoPagina,
        if (consulta.soloActivas) 'estado': 'ACTIVA',
        if (consulta.busqueda.trim().isNotEmpty)
          'search': consulta.busqueda.trim(),
        if (consulta.facultadId != null) 'facultad': consulta.facultadId,
      },
    );
    return Pagina.fromJson(response.data, Asignacion.fromJson);
  }

  Future<Pagina<Asignacion>> misEquipos(MisEquiposConsulta consulta) async {
    final response = await _api.dio.get<dynamic>(
      'mis-equipos/',
      queryParameters: {
        'page': consulta.pagina,
        'pageSize': consulta.tamanoPagina,
        if (consulta.busqueda.trim().isNotEmpty)
          'search': consulta.busqueda.trim(),
      },
    );
    return Pagina.fromJson(response.data, Asignacion.fromJson);
  }

  Future<Asignacion> crear({
    required String equipoCodigo,
    required int responsableId,
    required String fechaEntrega,
    String? fechaPrevista,
    String obsEntrega = '',
  }) async {
    final response = await _api.dio.post<dynamic>(
      'asignaciones/',
      data: {
        'equipoCodigo': equipoCodigo,
        'responsableId': responsableId,
        'fechaEntrega': fechaEntrega,
        if (fechaPrevista != null && fechaPrevista.isNotEmpty)
          'fechaPrevista': fechaPrevista,
        'obsEntrega': obsEntrega,
      },
    );
    return Asignacion.fromJson(mapaApi(response.data));
  }

  Future<Asignacion> detalle(int id) async {
    final response = await _api.dio.get<dynamic>('asignaciones/$id/');
    return Asignacion.fromJson(mapaApi(response.data));
  }

  Future<Asignacion> devolver({
    required int id,
    required String fechaDevolucion,
    required String obsDevolucion,
  }) async {
    final response = await _api.dio.post<dynamic>(
      'asignaciones/$id/devolver/',
      data: {
        'fechaDevolucion': fechaApi(fechaDevolucion),
        'obsDevolucion': obsDevolucion,
      },
    );
    return Asignacion.fromJson(mapaApi(response.data));
  }
}

final asignacionesRepositoryProvider = Provider<AsignacionesRepository>((ref) {
  return AsignacionesRepository(ref.watch(apiClientProvider));
});

final misEquiposProvider = FutureProvider.autoDispose
    .family<Pagina<Asignacion>, MisEquiposConsulta>((ref, consulta) {
      return ref.watch(asignacionesRepositoryProvider).misEquipos(consulta);
    });

final asignacionDetalleProvider = FutureProvider.autoDispose
    .family<Asignacion, int>((ref, id) {
      return ref.watch(asignacionesRepositoryProvider).detalle(id);
    });

final asignacionesProvider = FutureProvider.autoDispose
    .family<Pagina<Asignacion>, AsignacionesConsulta>((ref, consulta) {
      return ref.watch(asignacionesRepositoryProvider).listar(consulta);
    });
