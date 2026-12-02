import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticontrol_flutter/core/network/api_client.dart';
import 'package:ticontrol_flutter/core/network/api_response.dart';
import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/features/dashboard/domain/dashboard_stats.dart';

class DashboardRepository {
  DashboardRepository(this._api);

  final ApiClient _api;

  Future<DashboardStats> obtener() async {
    final response = await _api.dio.get<dynamic>('estadisticas/');
    final data = mapaApi(response.data);
    final equipos = mapaApi(data['equipos'] ?? data['inventario']);
    final mantenimientos = mapaApi(data['mantenimientos']);
    final asignaciones = mapaApi(data['asignaciones']);
    final solicitudes = mapaApi(data['solicitudes']);
    final usuarios = mapaApi(data['usuarios']);

    return DashboardStats(
      alcance: data['alcance']?.toString() ?? '',
      equipos: _entero(equipos['total']),
      operativos: _entero(equipos['operativos']),
      reparacion: _entero(equipos['reparacion'] ?? equipos['enMantenimiento']),
      baja: _entero(equipos['baja'] ?? equipos['dadosDeBaja']),
      porcentajeOperativo: _entero(equipos['porcentajeOperativo']),
      porTipo: _conteo(equipos['porTipo']),
      disponibles: _entero(asignaciones['disponibles']),
      asignacionesActivas: _entero(
        asignaciones['activas'] ??
            asignaciones['asignados'] ??
            data['equiposAsignados'],
      ),
      equiposAsignados: _entero(data['equiposAsignados']),
      devueltas: _entero(asignaciones['devueltas']),
      asignacionesVencidas: _entero(asignaciones['vencidas']),
      asignacionesPorVencer: _entero(asignaciones['porVencer']),
      tasaDevolucion: _entero(asignaciones['tasaDevolucion']),
      intervenciones: _entero(mantenimientos['total']),
      revisiones: _entero(mantenimientos['revisiones']),
      reparaciones: _entero(mantenimientos['reparaciones']),
      mantenimientosOperativos: _entero(mantenimientos['operativos']),
      solicitudesPendientes: _entero(solicitudes['pendientes']),
      solicitudesTotal: _entero(solicitudes['total']),
      solicitudesEnProceso: _entero(solicitudes['enProceso']),
      solicitudesResueltas: _entero(solicitudes['resueltas']),
      usuariosActivos: _entero(usuarios['activos']),
      usuariosTotal: _entero(usuarios['total']),
      tecnicosActivos: _entero(usuarios['tecnicos']),
    );
  }

  Future<List<EstadisticaFacultad>> estadisticasFacultades() async {
    final response = await _api.dio.get<dynamic>('estadisticas/facultades/');
    return listaApi(response.data).map(EstadisticaFacultad.fromJson).toList();
  }

  static Map<String, int> _conteo(Object? valor) {
    if (valor is! List) return const {};
    final resultado = <String, int>{};
    for (final item in valor.whereType<Map>()) {
      final etiqueta = item['etiqueta'] ?? item['label'] ?? item['tipo'];
      if (etiqueta != null) resultado['$etiqueta'] = _entero(item['total']);
    }
    return resultado;
  }

  static int _entero(Object? valor) {
    if (valor is int) return valor;
    return int.tryParse('$valor') ?? 0;
  }
}

final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) {
  return DashboardRepository(ref.watch(apiClientProvider));
});

final dashboardStatsProvider = FutureProvider.autoDispose<DashboardStats>((
  ref,
) {
  return ref.watch(dashboardRepositoryProvider).obtener();
});

final estadisticasFacultadesProvider =
    FutureProvider.autoDispose<List<EstadisticaFacultad>>((ref) {
      return ref.watch(dashboardRepositoryProvider).estadisticasFacultades();
    });
