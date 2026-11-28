import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticontrol_flutter/core/network/api_client.dart';
import 'package:ticontrol_flutter/core/network/api_response.dart';
import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/features/equipos/domain/ficha_equipo.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';

class EquiposFiltro {
  const EquiposFiltro({this.busqueda = '', this.estado});

  final String busqueda;
  final EstadoEquipo? estado;

  @override
  bool operator ==(Object other) {
    return other is EquiposFiltro &&
        other.busqueda == busqueda &&
        other.estado == estado;
  }

  @override
  int get hashCode => Object.hash(busqueda, estado);
}

class EquiposRepository {
  EquiposRepository(this._api);

  final ApiClient _api;

  Future<List<Equipo>> listar(EquiposFiltro filtro) async {
    final query = <String, dynamic>{};
    if (filtro.busqueda.trim().isNotEmpty) {
      query['search'] = filtro.busqueda.trim();
    }
    if (filtro.estado != null) query['estado'] = filtro.estado!.codigo;

    final response = await _api.dio.get<dynamic>(
      'equipos/',
      queryParameters: query,
    );
    return listaApi(response.data).map(Equipo.fromJson).toList();
  }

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
              .map((e) => Mantenimiento.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
    );
  }
}

final equiposRepositoryProvider = Provider<EquiposRepository>((ref) {
  return EquiposRepository(ref.watch(apiClientProvider));
});

final equiposProvider =
    FutureProvider.autoDispose.family<List<Equipo>, EquiposFiltro>((ref, filtro) {
  return ref.watch(equiposRepositoryProvider).listar(filtro);
});

final fichaEquipoProvider =
    FutureProvider.autoDispose.family<FichaEquipo, String>((ref, codigo) {
  return ref.watch(equiposRepositoryProvider).ficha(codigo);
});
