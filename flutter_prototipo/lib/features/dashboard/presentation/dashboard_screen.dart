import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/features/auth/data/auth_repository.dart';
import 'package:ticontrol_flutter/features/dashboard/data/dashboard_repository.dart';
import 'package:ticontrol_flutter/features/dashboard/domain/dashboard_stats.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';
import 'package:ticontrol_flutter/shared/widgets/widgets.dart';

/// Panel de control: saludo, banner de equipos en reparación y tarjetas KPI.
class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  final _autoRefreshKey = GlobalKey<AutoRefreshState>();

  Future<void> _refrescar() async {
    ref.invalidate(dashboardStatsProvider);
    await ref.read(dashboardStatsProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final usuario = ref.watch(authControllerProvider).user;
    final statsAsync = ref.watch(dashboardStatsProvider);
    final stats = statsAsync.valueOrNull;

    return AutoRefresh(
      key: _autoRefreshKey,
      onRefresh: _refrescar,
      child: stats != null
          ? _contenido(context, ref, usuario, stats)
          : statsAsync.when(
              loading: () => const CargandoVista(),
              error: (error, _) => ErrorVista(
                mensaje: mensajeDeError(error),
                onReintentar: _refrescar,
              ),
              data: (_) => const SizedBox(),
            ),
    );
  }

  Widget _contenido(
    BuildContext context,
    WidgetRef ref,
    UsuarioApp? usuario,
    DashboardStats stats,
  ) {
    final esAdmin = usuario?.rol == RolUsuario.admin;
    final esSolicitante = usuario?.rol == RolUsuario.solicitante;

    final kpis = <Widget>[
      KpiCard(
        icono: Icons.devices_rounded,
        valor: stats.equipos,
        etiqueta: 'Equipos en total',
        color: ctTurquesa,
      ),
      KpiCard(
        icono: Icons.check_circle_outline,
        valor: stats.operativos,
        etiqueta: 'Equipos operativos',
        color: ctExito,
      ),
      KpiCard(
        icono: Icons.build_circle_outlined,
        valor: stats.reparacion,
        etiqueta: 'En reparación',
        color: ctAviso,
      ),
      KpiCard(
        icono: Icons.cancel_outlined,
        valor: stats.baja,
        etiqueta: 'Dados de baja',
        color: const Color(0xFF94A3B8),
      ),
      if (esAdmin) ...[
        KpiCard(
          icono: Icons.group_outlined,
          valor: stats.usuariosActivos,
          etiqueta: 'Usuarios activos',
          color: ctInfo,
        ),
        KpiCard(
          icono: Icons.laptop_mac_rounded,
          valor: stats.disponibles,
          etiqueta: 'Equipos disponibles',
          color: ctExito,
        ),
        KpiCard(
          icono: Icons.how_to_reg_rounded,
          valor: stats.asignacionesActivas,
          etiqueta: 'Asignaciones activas',
          color: ctInfo,
        ),
        KpiCard(
          icono: Icons.archive_outlined,
          valor: stats.devueltas,
          etiqueta: 'Devoluciones',
          color: const Color(0xFF94A3B8),
        ),
      ],
      if (!esSolicitante) ...[
        KpiCard(
          icono: Icons.fact_check_outlined,
          valor: stats.intervenciones,
          etiqueta: esAdmin ? 'Intervenciones' : 'Mis intervenciones',
          color: ctTurquesa,
        ),
        KpiCard(
          icono: Icons.search_rounded,
          valor: stats.revisiones,
          etiqueta: 'Revisiones',
          color: ctInfo,
        ),
        KpiCard(
          icono: Icons.construction_rounded,
          valor: stats.reparaciones,
          etiqueta: 'Reparaciones',
          color: ctAviso,
        ),
      ],
      if (esSolicitante) ...[
        KpiCard(
          icono: Icons.inventory_2_outlined,
          valor: stats.equiposAsignados,
          etiqueta: 'Equipos a mi cargo',
          color: ctTurquesa,
        ),
        KpiCard(
          icono: Icons.support_agent_rounded,
          valor: stats.solicitudesPendientes,
          etiqueta: 'Solicitudes pendientes',
          color: ctAviso,
        ),
        KpiCard(
          icono: Icons.build_circle_outlined,
          valor: stats.solicitudesEnProceso,
          etiqueta: 'Solicitudes en proceso',
          color: ctInfo,
        ),
        KpiCard(
          icono: Icons.check_circle_outline,
          valor: stats.solicitudesResueltas,
          etiqueta: 'Solicitudes resueltas',
          color: ctExito,
        ),
      ],
    ];

    return RefreshIndicator(
      color: ctTurquesa,
      onRefresh: () =>
          _autoRefreshKey.currentState?.refreshNow() ?? _refrescar(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Hola, ${usuario?.nombre ?? 'bienvenido'}',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          Text(
            esAdmin
                ? 'Tu inventario se ve saludable hoy.'
                : esSolicitante
                ? 'Tu inventario y solicitudes, de un vistazo.'
                : 'Tu trabajo de hoy, de un vistazo.',
            style: const TextStyle(color: ctTextoSuave, fontSize: 13),
          ),
          const SizedBox(height: 4),
          const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.only(top: 4),
                child: Icon(Icons.circle, size: 8, color: ctTurquesa),
              ),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Sistema operativo · actualización cada 10 segundos',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: ctTextoMudo, fontSize: 11.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (stats.reparacion > 0)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: ctTurquesa.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: ctTurquesa.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      gradient: ctGradiente,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.build_rounded,
                      size: 18,
                      color: Color(0xFF04241F),
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${stats.reparacion} ${stats.reparacion == 1 ? 'equipo está' : 'equipos están'} en reparación',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const Text(
                          'Revisa la sección Equipos para mantener el inventario al día.',
                          style: TextStyle(fontSize: 11.5, color: ctTextoSuave),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          GridView.count(
            crossAxisCount: MediaQuery.of(context).size.width >= 900 ? 4 : 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: MediaQuery.of(context).size.width >= 900
                ? 2.1
                : 1.9,
            children: kpis,
          ),
          if (stats.porTipo.isNotEmpty) ...[
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Equipos por tipo',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const Spacer(),
                        Text(
                          '${stats.porcentajeOperativo}% operativo',
                          style: const TextStyle(
                            color: ctExito,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final entrada in stats.porTipo.entries)
                          if (entrada.value > 0)
                            Pill(
                              texto: '${entrada.key}: ${entrada.value}',
                              color: ctTextoSuave,
                            ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (esAdmin) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => context.push('/panel/estadisticas'),
              icon: const Icon(Icons.bar_chart_rounded, size: 18),
              label: const Text('Ver estadísticas por facultad'),
            ),
          ],
        ],
      ),
    );
  }
}
