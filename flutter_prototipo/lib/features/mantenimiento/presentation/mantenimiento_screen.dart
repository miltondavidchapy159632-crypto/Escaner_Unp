import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/features/mantenimiento/data/mantenimientos_repository.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';
import 'package:ticontrol_flutter/shared/widgets/widgets.dart';

/// Mantenimientos: el admin ve todo el historial; el técnico solo los suyos.
class MantenimientoScreen extends ConsumerWidget {
  const MantenimientoScreen({super.key});

  Future<void> _refrescar(WidgetRef ref) async {
    ref.invalidate(mantenimientosProvider);
    await ref.read(mantenimientosProvider.future);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usuario = ref.watch(authControllerProvider).user;
    final registrosAsync = ref.watch(mantenimientosProvider);
    final esAdmin = usuario?.rol == RolUsuario.admin;

    return registrosAsync.when(
      loading: () => const CargandoVista(),
      error: (error, _) => ErrorVista(
        mensaje: error.toString(),
        onReintentar: () => _refrescar(ref),
      ),
      data: (todosLosRegistros) {
        final registros = esAdmin
            ? List<Mantenimiento>.from(todosLosRegistros)
            : todosLosRegistros
                  .where((m) => m.tecnicoNombre == usuario?.nombre)
                  .toList();
        registros.sort((a, b) => b.fecha.compareTo(a.fecha));

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
              child: Row(
                children: [
                  Text(
                    esAdmin ? 'Mantenimiento técnico' : 'Mis mantenimientos',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${registros.length} intervenciones',
                    style: const TextStyle(color: ctTextoMudo, fontSize: 12),
                  ),
                ],
              ),
            ),
            Expanded(
              child: registros.isEmpty
                  ? const Center(
                      child: Text(
                        'Aún no registras intervenciones',
                        style: TextStyle(color: ctTextoMudo),
                      ),
                    )
                  : RefreshIndicator(
                      color: ctTurquesa,
                      onRefresh: () => _refrescar(ref),
                      child: ListView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                        itemCount: registros.length,
                        itemBuilder: (context, i) => _tarjeta(registros[i]),
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _tarjeta(Mantenimiento mantenimiento) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: ctInfo.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Icon(Icons.build_rounded, size: 20, color: ctInfo),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${mantenimiento.equipoCodigo} · ${mantenimiento.tipo.etiqueta}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    mantenimiento.descripcion,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: ctTextoSuave, fontSize: 11.5),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${mantenimiento.fecha} · ${mantenimiento.tecnicoNombre}',
                    style: const TextStyle(color: ctTextoMudo, fontSize: 10.5),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            PillEstado(estado: mantenimiento.resultado),
          ],
        ),
      ),
    );
  }
}
