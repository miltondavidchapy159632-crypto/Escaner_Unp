import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/network/api_exception.dart';
import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/features/asignaciones/data/asignaciones_repository.dart';
import 'package:ticontrol_flutter/features/auth/data/auth_repository.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';
import 'package:ticontrol_flutter/shared/widgets/widgets.dart';

class AsignacionDetalleScreen extends ConsumerStatefulWidget {
  const AsignacionDetalleScreen({super.key, required this.id});

  final int id;

  @override
  ConsumerState<AsignacionDetalleScreen> createState() =>
      _AsignacionDetalleScreenState();
}

class _AsignacionDetalleScreenState
    extends ConsumerState<AsignacionDetalleScreen> {
  Future<void> _refrescar() async {
    ref.invalidate(asignacionDetalleProvider(widget.id));
    await ref.read(asignacionDetalleProvider(widget.id).future);
  }

  Future<void> _devolver(Asignacion asignacion) async {
    final resultado = await showDialog<bool>(
      context: context,
      builder: (_) => _FormularioDevolucion(asignacion: asignacion),
    );
    if (resultado != true || !mounted) return;
    await _refrescar();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Devolución registrada correctamente.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(asignacionDetalleProvider(widget.id));
    final esAdmin = ref.watch(authControllerProvider).user?.esAdmin == true;
    return Scaffold(
      appBar: AppBar(
        title: Text('Asignación #${widget.id}'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: async.when(
        loading: () => const CargandoVista(),
        error: (error, _) => ErrorVista(
          mensaje: mensajeDeError(error),
          onReintentar: _refrescar,
        ),
        data: (asignacion) => RefreshIndicator(
          color: ctTurquesa,
          onRefresh: _refrescar,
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
                                '/equipo/${Uri.encodeComponent(asignacion.equipoCodigo)}',
                              ),
                              child: Text(
                                asignacion.equipoCodigo,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                          PillAsignacion(activa: asignacion.activa),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        asignacion.equipoDescripcion,
                        style: const TextStyle(color: ctTextoSuave),
                      ),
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
                      _dato('Responsable', asignacion.responsable),
                      if (asignacion.responsableUsername.isNotEmpty)
                        _dato('Usuario', '@${asignacion.responsableUsername}'),
                      if (asignacion.responsableId == null)
                        _dato('Cuenta', 'Histórica sin usuario asociado'),
                      _dato('Facultad', asignacion.facultadNombre),
                      _dato('Entrega', asignacion.fechaEntrega),
                      _dato(
                        'Devolución prevista',
                        asignacion.fechaPrevista ?? '—',
                      ),
                      if (asignacion.fechaDevolucion != null)
                        _dato('Devolución', asignacion.fechaDevolucion!),
                      _dato('Registrado por', asignacion.registradoPorNombre),
                      if (asignacion.devueltoPorNombre.isNotEmpty)
                        _dato('Devuelto por', asignacion.devueltoPorNombre),
                      if (asignacion.creadoEn.isNotEmpty)
                        _dato('Creado', asignacion.creadoEn),
                      if (asignacion.actualizadoEn.isNotEmpty)
                        _dato('Actualizado', asignacion.actualizadoEn),
                    ],
                  ),
                ),
              ),
              if (asignacion.obsEntrega.isNotEmpty) ...[
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Observaciones de entrega',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          asignacion.obsEntrega,
                          style: const TextStyle(color: ctTextoSuave),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (asignacion.obsDevolucion.isNotEmpty) ...[
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Observaciones de devolución',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          asignacion.obsDevolucion,
                          style: const TextStyle(color: ctTextoSuave),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (esAdmin && asignacion.activa) ...[
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: () => _devolver(asignacion),
                  icon: const Icon(Icons.assignment_return_rounded),
                  label: const Text('Registrar devolución'),
                ),
              ],
            ],
          ),
        ),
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

class _FormularioDevolucion extends ConsumerStatefulWidget {
  const _FormularioDevolucion({required this.asignacion});

  final Asignacion asignacion;

  @override
  ConsumerState<_FormularioDevolucion> createState() =>
      _FormularioDevolucionState();
}

class _FormularioDevolucionState extends ConsumerState<_FormularioDevolucion> {
  final _observacionesCtrl = TextEditingController();
  late DateTime _fecha;
  bool _guardando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fecha =
        DateTime.tryParse(fechaApi(widget.asignacion.fechaEntrega)) ??
        DateTime.now();
  }

  @override
  void dispose() {
    _observacionesCtrl.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final entrega = DateTime.tryParse(fechaApi(widget.asignacion.fechaEntrega));
    final hoy = DateTime.now();
    final seleccionada = DateTime(_fecha.year, _fecha.month, _fecha.day);
    if (entrega != null && seleccionada.isBefore(entrega)) {
      setState(
        () => _error = 'La devolución no puede ser anterior a la entrega.',
      );
      return;
    }
    if (seleccionada.isAfter(DateTime(hoy.year, hoy.month, hoy.day))) {
      setState(() => _error = 'La devolución no puede ser futura.');
      return;
    }
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      await ref
          .read(asignacionesRepositoryProvider)
          .devolver(
            id: widget.asignacion.id,
            fechaDevolucion: fechaApi(_fecha.toIso8601String()),
            obsDevolucion: _observacionesCtrl.text.trim(),
          );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _error = mensajeDeError(error);
      });
      if (error is ApiException && error.statusCode == 409) {
        await _refrescarAsignacion();
      }
    }
  }

  Future<void> _refrescarAsignacion() async {
    ref.invalidate(asignacionDetalleProvider(widget.asignacion.id));
    try {
      await ref.read(asignacionDetalleProvider(widget.asignacion.id).future);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final hoy = DateTime.now();
    return AlertDialog(
      title: const Text('Registrar devolución'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Fecha de devolución'),
                subtitle: Text(fechaApi(_fecha.toIso8601String())),
                trailing: const Icon(Icons.calendar_month_rounded),
                onTap: _guardando
                    ? null
                    : () async {
                        final entrega =
                            DateTime.tryParse(
                              fechaApi(widget.asignacion.fechaEntrega),
                            ) ??
                            DateTime(2020);
                        final seleccionada = await showDatePicker(
                          context: context,
                          initialDate: _fecha,
                          firstDate: entrega,
                          lastDate: DateTime(hoy.year, hoy.month, hoy.day),
                        );
                        if (seleccionada != null && mounted) {
                          setState(() => _fecha = seleccionada);
                        }
                      },
              ),
              TextField(
                controller: _observacionesCtrl,
                enabled: !_guardando,
                minLines: 3,
                maxLines: 5,
                decoration: const InputDecoration(
                  labelText: 'Observaciones de devolución',
                  alignLabelWithHint: true,
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: const TextStyle(color: ctPeligro, fontSize: 12),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _guardando ? null : () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _guardando ? null : _guardar,
          child: const Text('Confirmar devolución'),
        ),
      ],
    );
  }
}
