import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticontrol_flutter/core/network/api_client.dart';
import 'package:ticontrol_flutter/core/network/api_response.dart';
import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';

class MantenimientosConsulta extends ConsultaLista {
  const MantenimientosConsulta({
    super.busqueda,
    super.pagina,
    super.tamanoPagina,
    this.tipo,
    this.resultado,
    this.tecnico,
    this.facultadId,
  });

  final TipoMantenimiento? tipo;
  final EstadoEquipo? resultado;
  final String? tecnico;
  final int? facultadId;

  @override
  bool operator ==(Object other) =>
      other is MantenimientosConsulta &&
      other.busqueda == busqueda &&
      other.pagina == pagina &&
      other.tamanoPagina == tamanoPagina &&
      other.tipo == tipo &&
      other.resultado == resultado &&
      other.tecnico == tecnico &&
      other.facultadId == facultadId;

  @override
  int get hashCode => Object.hash(
    busqueda,
    pagina,
    tamanoPagina,
    tipo,
    resultado,
    tecnico,
    facultadId,
  );
}

class MantenimientosRepository {
  MantenimientosRepository(this._api);

  final ApiClient _api;

  Future<Pagina<Mantenimiento>> listar(MantenimientosConsulta consulta) async {
    final response = await _api.dio.get<dynamic>(
      'mantenimientos/',
      queryParameters: {
        'page': consulta.pagina,
        'pageSize': consulta.tamanoPagina,
        if (consulta.busqueda.trim().isNotEmpty)
          'search': consulta.busqueda.trim(),
        if (consulta.tipo != null) 'tipo': consulta.tipo!.codigo,
        if (consulta.resultado != null) 'resultado': consulta.resultado!.codigo,
        if (consulta.tecnico != null && consulta.tecnico!.isNotEmpty)
          'tecnico': consulta.tecnico,
        if (consulta.facultadId != null) 'facultad': consulta.facultadId,
      },
    );
    return Pagina.fromJson(response.data, Mantenimiento.fromJson);
  }

  Future<Mantenimiento> detalle(int id) async {
    final response = await _api.dio.get<dynamic>('mantenimientos/$id/');
    return Mantenimiento.fromJson(mapaApi(response.data));
  }

  Future<Mantenimiento> crear({
    required String equipoCodigo,
    required String fecha,
    required String? tecnico,
    required TipoMantenimiento tipo,
    required String descripcion,
    required String observaciones,
    required EstadoEquipo resultado,
    int? solicitudId,
  }) async {
    final response = await _api.dio.post<dynamic>(
      'mantenimientos/',
      data: {
        'equipoCodigo': equipoCodigo,
        'fecha': fechaApi(fecha),
        if (tecnico != null && tecnico.isNotEmpty) 'tecnico': tecnico,
        'tipo': tipo.codigo,
        'descripcion': descripcion,
        'observaciones': observaciones,
        'resultado': resultado.codigo,
        if (solicitudId != null) 'solicitudId': solicitudId,
      },
    );
    return Mantenimiento.fromJson(mapaApi(response.data));
  }
}

final mantenimientosRepositoryProvider = Provider<MantenimientosRepository>((
  ref,
) {
  return MantenimientosRepository(ref.watch(apiClientProvider));
});

final mantenimientosProvider = FutureProvider.autoDispose
    .family<Pagina<Mantenimiento>, MantenimientosConsulta>((ref, consulta) {
      return ref.watch(mantenimientosRepositoryProvider).listar(consulta);
    });

final mantenimientoDetalleProvider = FutureProvider.autoDispose
    .family<Mantenimiento, int>((ref, id) {
      return ref.watch(mantenimientosRepositoryProvider).detalle(id);
    });
