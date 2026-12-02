import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/network/api_exception.dart';
import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/features/auth/data/auth_repository.dart';
import 'package:ticontrol_flutter/features/catalogos/data/catalogos_repository.dart';
import 'package:ticontrol_flutter/features/mantenimiento/presentation/mantenimiento_form_screen.dart';
import 'package:ticontrol_flutter/features/solicitudes/data/solicitudes_repository.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';
import 'package:ticontrol_flutter/shared/widgets/widgets.dart';

class SolicitudDetalleScreen extends ConsumerStatefulWidget {
  const SolicitudDetalleScreen({super.key, required this.id});

  final int id;

  @override
  ConsumerState<SolicitudDetalleScreen> createState() =>
      _SolicitudDetalleScreenState();
}

class _SolicitudDetalleScreenState
    extends ConsumerState<SolicitudDetalleScreen> {
  final _autoRefreshKey = GlobalKey<AutoRefreshState>();
  bool _guardando = false;
  bool _formularioAbierto = false;

  Future<void> _refrescar() async {
    ref.invalidate(solicitudDetalleProvider(widget.id));
    await ref.read(solicitudDetalleProvider(widget.id).future);
  }

  Future<bool> _actualizar(Future<SolicitudMantenimiento> accion) async {
    if (_guardando) return false;
    setState(() => _guardando = true);
    try {
      await accion;
      await _refrescar();
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Solicitud actualizada correctamente.')),
      );
      return true;
    } catch (error) {
      if (!mounted) return false;
      final conflicto = error is ApiException && error.statusCode == 409;
      await _refrescar();
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            conflicto
                ? 'La solicitud cambió en otra sesión. ${mensajeDeError(error)}'
                : mensajeDeError(error),
          ),
        ),
      );
      return false;
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Future<void> _tomar(SolicitudMantenimiento solicitud) async {
    final usuario = ref.read(authControllerProvider).user;
    if (usuario == null) return;
    await _actualizar(
      ref
          .read(solicitudesRepositoryProvider)
          .actualizar(
            widget.id,
            estado: EstadoSolicitud.enProceso,
            tecnico: usuario.username,
            cambiarTecnico: solicitud.tecnicoAsignado == null,
          ),
    );
  }

  Future<void> _cancelar() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancelar solicitud'),
        content: const Text('La solicitud dejará de estar pendiente.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cancelar solicitud'),
          ),
        ],
      ),
    );
    if (confirmar != true) return;
    await _actualizar(
      ref
          .read(solicitudesRepositoryProvider)
          .actualizar(widget.id, estado: EstadoSolicitud.cancelada),
    );
  }

  Future<void> _gestionarAdmin(SolicitudMantenimiento solicitud) async {
    final consulta = TecnicosConsulta(
      facultadId: solicitud.facultadId,
      tamanoPagina: 100,
    );
    final tecnicos = await ref.read(tecnicosProvider(consulta).future);
    if (!mounted) return;
    final administrar = await showDialog<bool>(
      context: context,
      builder: (context) =>
          _FormularioGestion(solicitud: solicitud, tecnicos: tecnicos),
    );
    if (administrar != true || !mounted) return;
    await _refrescar();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Solicitud actualizada correctamente.')),
    );
  }

  Future<void> _resolverConIntervencion() async {
    final id = await showDialog<int>(
      context: context,
      builder: (context) => const _DialogoIntervencion(),
    );
    if (id == null || !mounted) return;
    await _actualizar(
      ref
          .read(solicitudesRepositoryProvider)
          .actualizar(
            widget.id,
            estado: EstadoSolicitud.resuelta,
            mantenimientoId: id,
          ),
    );
  }

  Future<void> _registrarIntervencion(SolicitudMantenimiento solicitud) async {
    setState(() => _formularioAbierto = true);
    final creada = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => MantenimientoFormScreen(
          solicitudId: solicitud.id,
          equipoCodigo: solicitud.equipoCodigo,
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _formularioAbierto = false);
    if (creada == true) {
      await _refrescar();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Intervención vinculada y solicitud actualizada.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final solicitudAsync = ref.watch(solicitudDetalleProvider(widget.id));
    final solicitud = solicitudAsync.valueOrNull;

    return Scaffold(
      appBar: AppBar(
        title: Text('Solicitud #${widget.id}'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: AutoRefresh(
        key: _autoRefreshKey,
        enabled: !_formularioAbierto && !_guardando,
        onRefresh: _refrescar,
        child: solicitud != null
            ? _contenido(solicitud)
            : solicitudAsync.when(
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

  Widget _contenido(SolicitudMantenimiento solicitud) {
    final usuario = ref.watch(authControllerProvider).user;
    final tecnico = solicitud.tecnicoAsignadoNombre.isNotEmpty
        ? solicitud.tecnicoAsignadoNombre
        : (solicitud.tecnicoAsignado ?? 'Sin asignar');
    final abierta =
        solicitud.estado == EstadoSolicitud.pendiente ||
        solicitud.estado == EstadoSolicitud.enProceso;
    final tecnicoPuedeTomar =
        usuario?.esTecnico == true &&
        solicitud.estado == EstadoSolicitud.pendiente &&
        (solicitud.tecnicoAsignado == null ||
            solicitud.tecnicoAsignado == usuario!.username);
    final tecnicoPuedeResolver =
        usuario?.esTecnico == true &&
        solicitud.estado == EstadoSolicitud.enProceso &&
        solicitud.tecnicoAsignado == usuario!.username;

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
                        child: Text(
                          solicitud.equipoCodigo,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      Pill(
                        texto: solicitud.prioridad.etiqueta,
                        color: switch (solicitud.prioridad) {
                          PrioridadSolicitud.alta => ctPeligro,
                          PrioridadSolicitud.media => ctAviso,
                          PrioridadSolicitud.baja => ctInfo,
                        },
                      ),
                    ],
                  ),
                  if (solicitud.equipoDescripcion.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      solicitud.equipoDescripcion,
                      style: const TextStyle(color: ctTextoSuave),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Pill(
                    texto: solicitud.estado.etiqueta,
                    color: switch (solicitud.estado) {
                      EstadoSolicitud.pendiente => ctAviso,
                      EstadoSolicitud.enProceso => ctInfo,
                      EstadoSolicitud.resuelta => ctExito,
                      EstadoSolicitud.cancelada => const Color(0xFF94A3B8),
                    },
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Falla reportada',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    solicitud.descripcion,
                    style: const TextStyle(color: ctTextoSuave, height: 1.45),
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
                  _dato(
                    'Solicitante',
                    solicitud.solicitanteNombre.isEmpty
                        ? solicitud.solicitante
                        : solicitud.solicitanteNombre,
                  ),
                  _dato('Facultad', solicitud.facultadNombre),
                  _dato('Técnico asignado', tecnico),
                  _dato('Creada', solicitud.creadoEn),
                  if (solicitud.actualizadoEn.isNotEmpty)
                    _dato('Actualizada', solicitud.actualizadoEn),
                  if (solicitud.mantenimientoId != null)
                    _dato(
                      'Intervención vinculada',
                      '#${solicitud.mantenimientoId}',
                    ),
                ],
              ),
            ),
          ),
          if (abierta &&
              (usuario?.esAdmin == true ||
                  usuario?.esTecnico == true ||
                  usuario?.esSolicitante == true)) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Gestionar solicitud',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),
                    if (_guardando)
                      const Center(
                        child: CircularProgressIndicator(color: ctTurquesa),
                      )
                    else ...[
                      if (usuario!.esAdmin)
                        FilledButton.icon(
                          onPressed: () => _gestionarAdmin(solicitud),
                          icon: const Icon(Icons.tune_rounded),
                          label: const Text('Asignar / cambiar estado'),
                        ),
                      if (tecnicoPuedeTomar)
                        FilledButton.icon(
                          onPressed: () => _tomar(solicitud),
                          icon: const Icon(Icons.pan_tool_outlined),
                          label: Text(
                            solicitud.tecnicoAsignado == null
                                ? 'Tomar e iniciar solicitud'
                                : 'Iniciar solicitud',
                          ),
                        ),
                      if (usuario.esAdmin || tecnicoPuedeResolver) ...[
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: () => _registrarIntervencion(solicitud),
                          icon: const Icon(Icons.build_rounded),
                          label: const Text('Registrar intervención vinculada'),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: _resolverConIntervencion,
                          icon: const Icon(Icons.task_alt_rounded),
                          label: const Text(
                            'Resolver con intervención existente',
                          ),
                        ),
                      ],
                      if (usuario.esSolicitante &&
                          solicitud.estado == EstadoSolicitud.pendiente) ...[
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: _cancelar,
                          icon: const Icon(Icons.cancel_outlined),
                          label: const Text('Cancelar solicitud'),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          ],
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
          width: 145,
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

class _FormularioGestion extends StatefulWidget {
  const _FormularioGestion({required this.solicitud, required this.tecnicos});

  final SolicitudMantenimiento solicitud;
  final List<UsuarioApp> tecnicos;

  @override
  State<_FormularioGestion> createState() => _FormularioGestionState();
}

class _FormularioGestionState extends State<_FormularioGestion> {
  late PrioridadSolicitud _prioridad;
  late EstadoSolicitud _estado;
  String? _tecnico;
  final _mantenimientoCtrl = TextEditingController();
  bool _guardando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _prioridad = widget.solicitud.prioridad;
    _estado = widget.solicitud.estado;
    _tecnico = widget.solicitud.tecnicoAsignado;
  }

  @override
  void dispose() {
    _mantenimientoCtrl.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final mantenimiento = int.tryParse(_mantenimientoCtrl.text.trim());
    if ((_estado == EstadoSolicitud.enProceso ||
            _estado == EstadoSolicitud.resuelta) &&
        _tecnico == null) {
      setState(() => _error = 'Asigne un técnico para este estado.');
      return;
    }
    if (_estado == EstadoSolicitud.resuelta && mantenimiento == null) {
      setState(
        () => _error = 'Indique la intervención que resolvió la solicitud.',
      );
      return;
    }
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      await ProviderScope.containerOf(context)
          .read(solicitudesRepositoryProvider)
          .actualizar(
            widget.solicitud.id,
            estado: _estado,
            prioridad: _prioridad,
            tecnico: _tecnico,
            cambiarTecnico: true,
            mantenimientoId: mantenimiento,
          );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _error = mensajeDeError(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Gestionar #${widget.solicitud.id}'),
    content: SizedBox(
      width: 520,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<PrioridadSolicitud>(
              initialValue: _prioridad,
              decoration: const InputDecoration(labelText: 'Prioridad'),
              items: [
                for (final prioridad in PrioridadSolicitud.values)
                  DropdownMenuItem(
                    value: prioridad,
                    child: Text(prioridad.etiqueta),
                  ),
              ],
              onChanged: _guardando
                  ? null
                  : (valor) {
                      if (valor != null) setState(() => _prioridad = valor);
                    },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey(_tecnico),
              initialValue: _tecnico,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Técnico asignado'),
              items: [
                const DropdownMenuItem(value: null, child: Text('Sin asignar')),
                for (final tecnico in widget.tecnicos)
                  DropdownMenuItem(
                    value: tecnico.username,
                    child: Text(
                      '${tecnico.nombre} (@${tecnico.username})',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: _guardando
                  ? null
                  : (valor) => setState(() => _tecnico = valor),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<EstadoSolicitud>(
              initialValue: _estado,
              decoration: const InputDecoration(labelText: 'Estado'),
              items: [
                for (final estado in [
                  EstadoSolicitud.pendiente,
                  EstadoSolicitud.enProceso,
                  EstadoSolicitud.resuelta,
                  EstadoSolicitud.cancelada,
                ])
                  if (widget.solicitud.estado == EstadoSolicitud.pendiente ||
                      estado != EstadoSolicitud.pendiente)
                    DropdownMenuItem(
                      value: estado,
                      child: Text(estado.etiqueta),
                    ),
              ],
              onChanged: _guardando
                  ? null
                  : (valor) {
                      if (valor != null) setState(() => _estado = valor);
                    },
            ),
            if (_estado == EstadoSolicitud.resuelta) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _mantenimientoCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'ID de la intervención *',
                ),
              ),
            ],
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
        child: const Text('Guardar cambios'),
      ),
    ],
  );
}

class _DialogoIntervencion extends StatefulWidget {
  const _DialogoIntervencion();

  @override
  State<_DialogoIntervencion> createState() => _DialogoIntervencionState();
}

class _DialogoIntervencionState extends State<_DialogoIntervencion> {
  final _idCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _idCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Vincular intervención'),
    content: TextField(
      controller: _idCtrl,
      autofocus: true,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(
        labelText: 'ID de la intervención',
        errorText: _error,
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: () {
          final id = int.tryParse(_idCtrl.text.trim());
          if (id == null || id <= 0) {
            setState(() => _error = 'Indique un ID válido.');
            return;
          }
          Navigator.pop(context, id);
        },
        child: const Text('Resolver solicitud'),
      ),
    ],
  );
}
