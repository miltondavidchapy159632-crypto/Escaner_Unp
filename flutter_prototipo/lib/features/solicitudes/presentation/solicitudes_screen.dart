import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/features/solicitudes/data/solicitudes_repository.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';
import 'package:ticontrol_flutter/shared/widgets/widgets.dart';

/// Pantalla de solicitudes de soporte y seguimiento por rol.
class SolicitudesScreen extends ConsumerWidget {
  const SolicitudesScreen({super.key});

  Future<void> _refrescar(WidgetRef ref) async {
    ref.invalidate(solicitudesProvider);
    await ref.read(solicitudesProvider.future);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usuario = ref.watch(authControllerProvider).user;
    final solicitudesAsync = ref.watch(solicitudesProvider);

    return solicitudesAsync.when(
      loading: () => const CargandoVista(),
      error: (error, _) => ErrorVista(
        mensaje: error.toString(),
        onReintentar: () => _refrescar(ref),
      ),
      data: (todasLasSolicitudes) {
        final visibles = usuario?.rol == RolUsuario.solicitante
            ? todasLasSolicitudes
                  .where((s) => s.solicitante == usuario?.username)
                  .toList()
            : todasLasSolicitudes;

        return RefreshIndicator(
          color: ctTurquesa,
          onRefresh: () => _refrescar(ref),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                usuario?.rol == RolUsuario.solicitante
                    ? 'Mis solicitudes de soporte'
                    : 'Bandeja de solicitudes',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              if (visibles.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: Text('No hay solicitudes registradas.'),
                  ),
                )
              else
                for (final solicitud in visibles)
                  Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      leading: const Icon(
                        Icons.support_agent_rounded,
                        color: ctTurquesa,
                      ),
                      title: Text(
                        '#${solicitud.id} · ${solicitud.equipoCodigo} (${solicitud.prioridad.etiqueta})',
                      ),
                      subtitle: Text(
                        '${solicitud.descripcion}\n'
                        'Estado: ${solicitud.estado.etiqueta} · '
                        'Técnico: ${solicitud.tecnicoAsignadoNombre.isNotEmpty ? solicitud.tecnicoAsignadoNombre : (solicitud.tecnicoAsignado ?? 'Sin asignar')}',
                      ),
                      isThreeLine: true,
                    ),
                  ),
            ],
          ),
        );
      },
    );
  }
}
