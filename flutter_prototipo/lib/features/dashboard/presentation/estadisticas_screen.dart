import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/features/auth/data/auth_repository.dart';
import 'package:ticontrol_flutter/features/dashboard/data/dashboard_repository.dart';
import 'package:ticontrol_flutter/shared/widgets/widgets.dart';

class EstadisticasScreen extends ConsumerStatefulWidget {
  const EstadisticasScreen({super.key});

  @override
  ConsumerState<EstadisticasScreen> createState() => _EstadisticasScreenState();
}

class _EstadisticasScreenState extends ConsumerState<EstadisticasScreen> {
  Future<void> _refrescar() async {
    ref.invalidate(estadisticasFacultadesProvider);
    await ref.read(estadisticasFacultadesProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(estadisticasFacultadesProvider);
    return AutoRefresh(
      onRefresh: _refrescar,
      child: async.when(
        loading: () => const CargandoVista(),
        error: (error, _) => ErrorVista(
          mensaje: mensajeDeError(error),
          onReintentar: _refrescar,
        ),
        data: (facultades) {
          final total = facultades.fold(
            0,
            (suma, facultad) => suma + facultad.total,
          );
          final operativos = facultades.fold(
            0,
            (suma, facultad) => suma + facultad.operativos,
          );
          final mantenimiento = facultades.fold(
            0,
            (suma, facultad) => suma + facultad.enMantenimiento,
          );
          final disponibles = facultades.fold(
            0,
            (suma, facultad) => suma + facultad.disponibles,
          );
          return RefreshIndicator(
            color: ctTurquesa,
            onRefresh: _refrescar,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'Estadísticas por facultad',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                GridView.count(
                  crossAxisCount: MediaQuery.of(context).size.width >= 900
                      ? 4
                      : 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: MediaQuery.of(context).size.width >= 900
                      ? 2.1
                      : 1.8,
                  children: [
                    KpiCard(
                      icono: Icons.devices_rounded,
                      valor: total,
                      etiqueta: 'Equipos',
                      color: ctTurquesa,
                    ),
                    KpiCard(
                      icono: Icons.check_circle_outline,
                      valor: operativos,
                      etiqueta: 'Operativos',
                      color: ctExito,
                    ),
                    KpiCard(
                      icono: Icons.build_rounded,
                      valor: mantenimiento,
                      etiqueta: 'En mantenimiento',
                      color: ctAviso,
                    ),
                    KpiCard(
                      icono: Icons.inventory_2_outlined,
                      valor: disponibles,
                      etiqueta: 'Disponibles',
                      color: ctInfo,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                for (final facultad in facultades)
                  Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  facultad.nombre,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              if (!facultad.activa)
                                const Pill(
                                  texto: 'Inactiva',
                                  color: ctTextoMudo,
                                ),
                            ],
                          ),
                          if (facultad.codigo?.isNotEmpty == true) ...[
                            const SizedBox(height: 2),
                            Text(
                              facultad.codigo!,
                              style: const TextStyle(
                                color: ctTextoMudo,
                                fontSize: 11,
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              Pill(
                                texto: 'Total: ${facultad.total}',
                                color: ctTextoSuave,
                              ),
                              Pill(
                                texto: 'Operativos: ${facultad.operativos}',
                                color: ctExito,
                              ),
                              Pill(
                                texto:
                                    'Mantenimiento: ${facultad.enMantenimiento}',
                                color: ctAviso,
                              ),
                              Pill(
                                texto: 'Baja: ${facultad.dadosDeBaja}',
                                color: ctTextoMudo,
                              ),
                              Pill(
                                texto: 'Disponibles: ${facultad.disponibles}',
                                color: ctInfo,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
