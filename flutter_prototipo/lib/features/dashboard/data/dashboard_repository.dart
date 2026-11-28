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

    return DashboardStats(
      equipos: _entero(equipos['total']),
      operativos: _entero(equipos['operativos']),
      reparacion: _entero(equipos['reparacion'] ?? equipos['enMantenimiento']),
      baja: _entero(equipos['baja'] ?? equipos['dadosDeBaja']),
      disponibles: _entero(asignaciones['disponibles']),
      asignacionesActivas:
          _entero(asignaciones['asignados'] ?? data['equiposAsignados']),
      devueltas: _entero(asignaciones['devueltas']),
      intervenciones: _entero(mantenimientos['total']),
      revisiones: _entero(mantenimientos['revisiones']),
      reparaciones: _entero(mantenimientos['reparaciones']),
      solicitudesPendientes: _entero(solicitudes['pendientes']),
    );
  }

  static int _entero(Object? valor) {
    if (valor is int) return valor;
    return int.tryParse('$valor') ?? 0;
  }
}

final dashboardRepositoryProvider = Provider<DashboardRepository>((ref) {
  return DashboardRepository(ref.watch(apiClientProvider));
});

final dashboardStatsProvider = FutureProvider.autoDispose<DashboardStats>((ref) {
  return ref.watch(dashboardRepositoryProvider).obtener();
});
