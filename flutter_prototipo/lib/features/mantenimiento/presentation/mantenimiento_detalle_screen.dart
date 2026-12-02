import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/features/auth/data/auth_repository.dart';
import 'package:ticontrol_flutter/features/mantenimiento/data/mantenimientos_repository.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';
import 'package:ticontrol_flutter/shared/widgets/widgets.dart';

class MantenimientoDetalleScreen extends ConsumerStatefulWidget {
  const MantenimientoDetalleScreen({super.key, required this.id});

  final int id;

  @override
  ConsumerState<MantenimientoDetalleScreen> createState() =>
      _MantenimientoDetalleScreenState();
}

class _MantenimientoDetalleScreenState
    extends ConsumerState<MantenimientoDetalleScreen> {
  final _autoRefreshKey = GlobalKey<AutoRefreshState>();

  Future<void> _refrescar() async {
    ref.invalidate(mantenimientoDetalleProvider(widget.id));
    await ref.read(mantenimientoDetalleProvider(widget.id).future);
  }

  @override
  Widget build(BuildContext context) {
    final registroAsync = ref.watch(mantenimientoDetalleProvider(widget.id));
    final registro = registroAsync.valueOrNull;
    return Scaffold(
      appBar: AppBar(
        title: Text('Intervención #${widget.id}'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: AutoRefresh(
        key: _autoRefreshKey,
        onRefresh: _refrescar,
        child: registro != null
            ? _contenido(registro)
            : registroAsync.when(
                loading: () => const CargandoVista(),
                error: (error, _) => ErrorVista(
                  mensaje: mensajeDeError(error),
                  onReintentar: _refrescar,
                ),
                data: (_) => const SizedBox(),
              ),
      ),
    );
  }

  Widget _contenido(Mantenimiento mantenimiento) {
    final usuario = ref.watch(authControllerProvider).user;
    return RefreshIndicator(
      color: ctTurquesa,
      onRefresh: () =>
          _autoRefreshKey.currentState?.refreshNow() ?? _refrescar(),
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
                        child: InkWell(
                          onTap: () => context.push(
                            '/equipo/${Uri.encodeComponent(mantenimiento.equipoCodigo)}',
                          ),
                          child: Text(
                            mantenimiento.equipoCodigo,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                      PillEstado(estado: mantenimiento.resultado),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    mantenimiento.equipoDescripcion,
                    style: const TextStyle(color: ctTextoSuave),
                  ),
                  const SizedBox(height: 12),
                  Pill(texto: mantenimiento.tipo.etiqueta, color: ctInfo),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Trabajo realizado',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    mantenimiento.descripcion,
                    style: const TextStyle(color: ctTextoSuave, height: 1.4),
                  ),
                  if (mantenimiento.observaciones.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const Text(
                      'Observaciones',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      mantenimiento.observaciones,
                      style: const TextStyle(color: ctTextoSuave),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _dato('Fecha', mantenimiento.fecha),
                  _dato('Técnico ejecutor', mantenimiento.tecnicoNombre),
                  if (usuario?.esAdmin == true)
                    _dato('Registrado por', mantenimiento.registradoPorNombre),
                  _dato('Facultad', mantenimiento.facultadNombre),
                  _dato(
                    'Estado anterior',
                    mantenimiento.estadoAnterior.etiqueta,
                  ),
                  _dato('Estado final', mantenimiento.estadoNuevo.etiqueta),
                  if (mantenimiento.solicitudOrigenId != null)
                    _dato(
                      'Solicitud vinculada',
                      '#${mantenimiento.solicitudOrigenId}',
                    ),
                  if (mantenimiento.creadoEn.isNotEmpty)
                    _dato('Creado', mantenimiento.creadoEn),
                  if (mantenimiento.actualizadoEn.isNotEmpty)
                    _dato('Actualizado', mantenimiento.actualizadoEn),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dato(String etiqueta, String valor) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 150,
          child: Text(
            etiqueta,
            style: const TextStyle(color: ctTextoMudo, fontSize: 12),
          ),
        ),
        Expanded(
          child: Text(
            valor.isEmpty ? 'Sin información' : valor,
            style: const TextStyle(fontSize: 12.5),
          ),
        ),
      ],
    ),
  );
}
