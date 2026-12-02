import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/features/auth/data/auth_repository.dart';
import 'package:ticontrol_flutter/features/equipos/data/equipos_repository.dart';
import 'package:ticontrol_flutter/features/equipos/domain/ficha_equipo.dart';
import 'package:ticontrol_flutter/features/equipos/presentation/equipo_form_screen.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';
import 'package:ticontrol_flutter/shared/widgets/widgets.dart';

/// Ficha completa de un equipo con historial y etiqueta.
class EquipoDetalleScreen extends ConsumerWidget {
  const EquipoDetalleScreen({super.key, required this.codigo});

  final String codigo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fichaAsync = ref.watch(fichaEquipoProvider(codigo));
    final detalleAsync = ref.watch(equipoDetalleProvider(codigo));
    final esAdmin = ref.watch(authControllerProvider).user?.esAdmin == true;

    return Scaffold(
      appBar: AppBar(
        title: Text(codigo),
        actions: [
          if (esAdmin && detalleAsync.valueOrNull != null)
            IconButton(
              tooltip: 'Editar equipo',
              icon: const Icon(Icons.edit_outlined, color: ctTextoSuave),
              onPressed: () => _editar(context, ref, detalleAsync.value!),
            ),
          IconButton(
            tooltip: 'Imprimir etiqueta',
            icon: const Icon(Icons.print_rounded, color: ctTextoSuave),
            onPressed: fichaAsync.valueOrNull == null
                ? null
                : () => _mostrarEtiqueta(context, fichaAsync.value!.equipo),
          ),
        ],
      ),
      body: fichaAsync.when(
        loading: () => const CargandoVista(),
        error: (error, _) => ErrorVista(
          mensaje: mensajeDeError(error),
          onReintentar: () => ref.invalidate(fichaEquipoProvider(codigo)),
        ),
        data: (ficha) => _contenido(context, ref, ficha),
      ),
    );
  }

  Future<void> _editar(
    BuildContext context,
    WidgetRef ref,
    Equipo equipo,
  ) async {
    final guardado = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => EquipoFormScreen(equipo: equipo)),
    );
    if (guardado == true) {
      ref.invalidate(equipoDetalleProvider(codigo));
      ref.invalidate(fichaEquipoProvider(codigo));
      ref.invalidate(equiposProvider);
    }
  }

  Widget _contenido(BuildContext context, WidgetRef ref, FichaEquipo ficha) {
    final equipo = ficha.equipo;
    final asignacion = ficha.asignacionActiva;

    return RefreshIndicator(
      color: ctTurquesa,
      onRefresh: () async {
        ref.invalidate(fichaEquipoProvider(codigo));
        await ref.read(fichaEquipoProvider(codigo).future);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          equipo.descripcion,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      PillEstado(estado: equipo.estado),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _fila('Código', equipo.codigo),
                  _fila('Tipo', equipo.tipo),
                  _fila('Marca / Modelo', '${equipo.marca} ${equipo.modelo}'),
                  _fila('Serie', equipo.serie),
                  _fila('Adquisición', equipo.fechaAdquisicion),
                  _fila('Ubicación', equipo.ubicacion),
                  if (equipo.facultadNombre.isNotEmpty)
                    _fila('Facultad', equipo.facultadNombre),
                  _fila(
                    'Observaciones',
                    equipo.observaciones.isEmpty ? '—' : equipo.observaciones,
                  ),
                  _fila(
                    'Responsable',
                    asignacion?.responsable ?? 'Sin asignación activa',
                  ),
                ],
              ),
            ),
          ),
          if (asignacion != null) ...[
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Asignación activa',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _fila('Responsable', asignacion.responsable),
                    if (asignacion.responsableUsername.isNotEmpty)
                      _fila('Usuario', '@${asignacion.responsableUsername}'),
                    if (asignacion.responsableId == null)
                      _fila('Cuenta', 'Histórica (sin usuario asociado)'),
                    _fila('Entrega', asignacion.fechaEntrega),
                    _fila(
                      'Devolución prevista',
                      asignacion.fechaPrevista ?? '—',
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          const Text(
            'Historial de mantenimiento',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          if (ficha.historial.isEmpty)
            const Text(
              'Sin mantenimientos registrados.',
              style: TextStyle(color: ctTextoMudo, fontSize: 12.5),
            )
          else
            for (final m in ficha.historial)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const Icon(
                    Icons.history_rounded,
                    color: ctTextoSuave,
                  ),
                  title: Text(
                    '${m.tipo.etiqueta} · ${m.fecha}',
                    style: const TextStyle(fontSize: 13),
                  ),
                  subtitle: Text(
                    m.descripcion,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: PillEstado(estado: m.resultado),
                ),
              ),
        ],
      ),
    );
  }

  Widget _fila(String etiqueta, String valor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              etiqueta,
              style: const TextStyle(color: ctTextoMudo, fontSize: 12.5),
            ),
          ),
          Expanded(
            child: Text(
              valor.isEmpty ? '—' : valor,
              style: const TextStyle(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  void _mostrarEtiqueta(BuildContext context, Equipo equipo) {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'CONTROL TI',
                    style: TextStyle(
                      color: Colors.black,
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                      letterSpacing: 1,
                    ),
                  ),
                  Text(
                    'INVENTARIO',
                    style: TextStyle(
                      color: Colors.black54,
                      fontSize: 9,
                      letterSpacing: 1,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                equipo.codigo,
                style: const TextStyle(
                  color: Colors.black,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.black),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.qr_code_rounded, color: Colors.black, size: 28),
                    SizedBox(width: 8),
                    Text(
                      'VISTA PREVIA · SIN IMPRESIÓN',
                      style: TextStyle(color: Colors.black54, fontSize: 10),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${equipo.tipo} · ${equipo.marca} ${equipo.modelo}',
                style: const TextStyle(color: Colors.black, fontSize: 10),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cerrar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
