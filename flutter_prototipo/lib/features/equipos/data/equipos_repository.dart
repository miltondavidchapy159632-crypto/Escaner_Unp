import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticontrol_flutter/core/network/api_client.dart';
import 'package:ticontrol_flutter/core/network/api_response.dart';
import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/features/equipos/domain/ficha_equipo.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';

class EquiposFiltro {
  const EquiposFiltro({
    this.busqueda = '',
    this.estado,
    this.tipo,
    this.facultadId,
  });

  final String busqueda;
  final EstadoEquipo? estado;
  final TipoEquipo? tipo;
  final int? facultadId;

  @override
  bool operator ==(Object other) {
    return other is EquiposFiltro &&
        other.busqueda == busqueda &&
        other.estado == estado &&
        other.tipo == tipo &&
        other.facultadId == facultadId;
  }

  @override
  int get hashCode => Object.hash(busqueda, estado, tipo, facultadId);
}

class EquiposConsulta {
  const EquiposConsulta({
    this.filtro = const EquiposFiltro(),
    this.pagina = 1,
    this.tamanoPagina = tamanoPaginaApi,
  });

  final EquiposFiltro filtro;
  final int pagina;
  final int tamanoPagina;

  @override
  bool operator ==(Object other) {
    return other is EquiposConsulta &&
        other.filtro == filtro &&
        other.pagina == pagina &&
        other.tamanoPagina == tamanoPagina;
  }

  @override
  int get hashCode => Object.hash(filtro, pagina, tamanoPagina);
}

class EquiposDisponiblesConsulta extends ConsultaLista {
  const EquiposDisponiblesConsulta({
    super.busqueda,
    super.pagina,
    super.tamanoPagina,
    this.tipo,
  });

  final TipoEquipo? tipo;

  @override
  bool operator ==(Object other) =>
      other is EquiposDisponiblesConsulta &&
      other.busqueda == busqueda &&
      other.pagina == pagina &&
      other.tamanoPagina == tamanoPagina &&
      other.tipo == tipo;

  @override
  int get hashCode => Object.hash(busqueda, pagina, tamanoPagina, tipo);
}

class EquiposRepository {
  EquiposRepository(this._api);

  final ApiClient _api;

  Future<Pagina<Equipo>> listar(EquiposConsulta consulta) async {
    final filtro = consulta.filtro;
    final query = <String, dynamic>{
      'page': consulta.pagina,
      'pageSize': consulta.tamanoPagina,
    };
    if (filtro.busqueda.trim().isNotEmpty) {
      query['search'] = filtro.busqueda.trim();
    }
    if (filtro.estado != null) query['estado'] = filtro.estado!.codigo;
    if (filtro.tipo != null) query['tipo'] = filtro.tipo!.codigo;
    if (filtro.facultadId != null) query['facultad'] = filtro.facultadId;

    final response = await _api.dio.get<dynamic>(
      'equipos/',
      queryParameters: query,
    );
    return Pagina.fromJson(response.data, Equipo.fromJson);
  }

  Future<Pagina<Equipo>> disponibles(
    EquiposDisponiblesConsulta consulta,
  ) async {
    final response = await _api.dio.get<dynamic>(
      'equipos/disponibles/',
      queryParameters: {
        'page': consulta.pagina,
        'pageSize': consulta.tamanoPagina,
        if (consulta.busqueda.trim().isNotEmpty)
          'search': consulta.busqueda.trim(),
        if (consulta.tipo != null) 'tipo': consulta.tipo!.codigo,
      },
    );
    return Pagina.fromJson(response.data, Equipo.fromJson);
  }

  Future<Equipo> detalle(String codigo) async {
    final response = await _api.dio.get<dynamic>(
      'equipos/${Uri.encodeComponent(codigo)}/',
    );
    return Equipo.fromJson(mapaApi(response.data));
  }

  Future<Equipo> crear({
    required String codigo,
    required TipoEquipo tipo,
    required String marca,
    required String modelo,
    required String serie,
    required String fechaAdquisicion,
    required int facultadId,
    required EstadoEquipo estado,
    required String ubicacion,
    required String observaciones,
  }) async {
    final response = await _api.dio.post<dynamic>(
      'equipos/',
      data: _payload(
        codigo: codigo,
        tipo: tipo,
        marca: marca,
        modelo: modelo,
        serie: serie,
        fechaAdquisicion: fechaAdquisicion,
        facultadId: facultadId,
        estado: estado,
        ubicacion: ubicacion,
        observaciones: observaciones,
      ),
    );
    return Equipo.fromJson(mapaApi(response.data));
  }

  Future<Equipo> actualizar(
    String codigo, {
    required TipoEquipo tipo,
    required String marca,
    required String modelo,
    required String serie,
    required String fechaAdquisicion,
    required int facultadId,
    required EstadoEquipo estado,
    required String ubicacion,
    required String observaciones,
  }) async {
    final response = await _api.dio.patch<dynamic>(
      'equipos/${Uri.encodeComponent(codigo)}/',
      data: _payload(
        codigo: codigo,
        tipo: tipo,
        marca: marca,
        modelo: modelo,
        serie: serie,
        fechaAdquisicion: fechaAdquisicion,
        facultadId: facultadId,
        estado: estado,
        ubicacion: ubicacion,
        observaciones: observaciones,
      ),
    );
    return Equipo.fromJson(mapaApi(response.data));
  }

  static Map<String, dynamic> _payload({
    required String codigo,
    required TipoEquipo tipo,
    required String marca,
    required String modelo,
    required String serie,
    required String fechaAdquisicion,
    required int facultadId,
    required EstadoEquipo estado,
    required String ubicacion,
    required String observaciones,
  }) => {
    'codigo': codigo.trim().toUpperCase(),
    'tipo': tipo.codigo,
    'marca': marca.trim(),
    'modelo': modelo.trim(),
    'serie': serie.trim().toUpperCase(),
    'fechaAdquisicion': fechaApi(fechaAdquisicion),
    'facultadId': facultadId,
    'estado': estado.codigo,
    'ubicacion': ubicacion.trim(),
    'observaciones': observaciones.trim(),
  };

  Future<FichaEquipo> ficha(String codigo) async {
    final response = await _api.dio.get<dynamic>(
      'escaner/${Uri.encodeComponent(codigo)}/',
    );
    final data = mapaApi(response.data);
    final equipoJson = mapaApi(data['equipo']);
    final asignacionJson = data['asignacionActiva'];
    final historialJson = data['historial'];

    return FichaEquipo(
      equipo: Equipo.fromJson(equipoJson),
      asignacionActiva: asignacionJson is Map
          ? Asignacion.fromJson(Map<String, dynamic>.from(asignacionJson))
          : null,
      historial: historialJson is List
          ? historialJson
                .whereType<Map>()
                .map(
                  (e) => Mantenimiento.fromJson(Map<String, dynamic>.from(e)),
                )
                .toList()
          : const [],
    );
  }
}

final equiposRepositoryProvider = Provider<EquiposRepository>((ref) {
  return EquiposRepository(ref.watch(apiClientProvider));
});

final equiposProvider = FutureProvider.autoDispose
    .family<Pagina<Equipo>, EquiposConsulta>((ref, consulta) {
      return ref.watch(equiposRepositoryProvider).listar(consulta);
    });

final equiposDisponiblesProvider = FutureProvider.autoDispose
    .family<Pagina<Equipo>, EquiposDisponiblesConsulta>((ref, consulta) {
      return ref.watch(equiposRepositoryProvider).disponibles(consulta);
    });

final equipoDetalleProvider = FutureProvider.autoDispose.family<Equipo, String>(
  (ref, codigo) {
    return ref.watch(equiposRepositoryProvider).detalle(codigo);
  },
);

final fichaEquipoProvider = FutureProvider.autoDispose
    .family<FichaEquipo, String>((ref, codigo) {
      return ref.watch(equiposRepositoryProvider).ficha(codigo);
    });
