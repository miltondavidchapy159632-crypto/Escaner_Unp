import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/features/auth/data/auth_repository.dart';
import 'package:ticontrol_flutter/features/catalogos/data/catalogos_repository.dart';
import 'package:ticontrol_flutter/features/equipos/data/equipos_repository.dart';
import 'package:ticontrol_flutter/features/mantenimiento/data/mantenimientos_repository.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';
import 'package:ticontrol_flutter/shared/widgets/widgets.dart';

class MantenimientoFormScreen extends ConsumerStatefulWidget {
  const MantenimientoFormScreen({
    super.key,
    this.solicitudId,
    this.equipoCodigo,
  });

  final int? solicitudId;
  final String? equipoCodigo;

  @override
  ConsumerState<MantenimientoFormScreen> createState() =>
      _MantenimientoFormScreenState();
}

class _MantenimientoFormScreenState
    extends ConsumerState<MantenimientoFormScreen> {
  final _busquedaCtrl = TextEditingController();
  final _descripcionCtrl = TextEditingController();
  final _observacionesCtrl = TextEditingController();
  String _busqueda = '';
  Equipo? _equipo;
  String? _tecnico;
  DateTime _fecha = DateTime.now();
  TipoMantenimiento _tipo = TipoMantenimiento.revision;
  EstadoEquipo _resultado = EstadoEquipo.operativo;
  bool _guardando = false;
  String? _error;

  bool get _bloquearEquipo => widget.equipoCodigo?.isNotEmpty == true;

  EquiposConsulta get _consultaEquipos => EquiposConsulta(
    filtro: EquiposFiltro(
      busqueda: _busqueda.isEmpty ? widget.equipoCodigo ?? '' : _busqueda,
    ),
    tamanoPagina: 100,
  );

  @override
  void initState() {
    super.initState();
    final usuario = ref.read(authControllerProvider).user;
    if (usuario?.esTecnico == true) _tecnico = usuario!.username;
  }

  @override
  void dispose() {
    _busquedaCtrl.dispose();
    _descripcionCtrl.dispose();
    _observacionesCtrl.dispose();
    super.dispose();
  }

  Future<void> _elegirFecha() async {
    final hoy = DateTime.now();
    final seleccionada = await showDatePicker(
      context: context,
      initialDate: _fecha,
      firstDate: DateTime(2020),
      lastDate: DateTime(hoy.year, hoy.month, hoy.day),
    );
    if (seleccionada != null && mounted) {
      setState(() => _fecha = seleccionada);
    }
  }

  Future<void> _guardar() async {
    final usuario = ref.read(authControllerProvider).user;
    final equipo = _equipo;
    final tecnico = usuario?.esTecnico == true ? usuario!.username : _tecnico;
    if (equipo == null ||
        tecnico == null ||
        equipo.estado == EstadoEquipo.dadoDeBaja) {
      setState(() => _error = 'Seleccione un equipo y un técnico válido.');
      return;
    }
    if (_descripcionCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Describa la intervención realizada.');
      return;
    }
    if (usuario?.esTecnico == true && _resultado == EstadoEquipo.dadoDeBaja) {
      setState(
        () => _error =
            'Solo un administrador puede confirmar una baja definitiva.',
      );
      return;
    }

    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      await ref
          .read(mantenimientosRepositoryProvider)
          .crear(
            equipoCodigo: equipo.codigo,
            fecha: fechaApi(_fecha.toIso8601String()),
            tecnico: tecnico,
            tipo: _tipo,
            descripcion: _descripcionCtrl.text.trim(),
            observaciones: _observacionesCtrl.text.trim(),
            resultado: _resultado,
            solicitudId: widget.solicitudId,
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _error = mensajeDeError(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final usuario = ref.watch(authControllerProvider).user;
    final equiposAsync = ref.watch(equiposProvider(_consultaEquipos));
    final equipos = (equiposAsync.valueOrNull?.results ?? const <Equipo>[])
        .where(
          (equipo) => _bloquearEquipo
              ? equipo.codigo.toUpperCase() ==
                    widget.equipoCodigo!.toUpperCase()
              : equipo.estado != EstadoEquipo.dadoDeBaja,
        )
        .toList(growable: false);
    if (_equipo == null && equipos.isNotEmpty && _bloquearEquipo) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _equipo == null) setState(() => _equipo = equipos.first);
      });
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Registrar mantenimiento')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (widget.solicitudId != null)
                Card(
                  color: ctTurquesa.withValues(alpha: 0.08),
                  child: ListTile(
                    leading: const Icon(Icons.link_rounded, color: ctTurquesa),
                    title: Text(
                      'Se vinculará a la solicitud #${widget.solicitudId}',
                    ),
                    subtitle: const Text(
                      'La intervención actualizará su estado automáticamente.',
                    ),
                  ),
                ),
              if (!_bloquearEquipo) ...[
                TextField(
                  controller: _busquedaCtrl,
                  enabled: !_guardando,
                  onChanged: (valor) => setState(() {
                    _busqueda = valor;
                    _equipo = null;
                    _tecnico = usuario?.esTecnico == true
                        ? usuario!.username
                        : null;
                  }),
                  decoration: const InputDecoration(
                    labelText: 'Buscar equipo',
                    hintText: 'Código, marca, modelo o serie',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
                const SizedBox(height: 8),
                if (_equipo != null)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(_equipo!.codigo),
                    subtitle: Text(_equipo!.descripcion),
                    trailing: IconButton(
                      onPressed: _guardando
                          ? null
                          : () => setState(() => _equipo = null),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ),
                SizedBox(
                  height: 180,
                  child: equiposAsync.when(
                    loading: () => const CargandoVista(),
                    error: (error, _) => ErrorVista(
                      mensaje: mensajeDeError(error),
                      onReintentar: () =>
                          ref.invalidate(equiposProvider(_consultaEquipos)),
                    ),
                    data: (_) => equipos.isEmpty
                        ? const VacioVista(
                            mensaje: 'No se encontraron equipos.',
                          )
                        : ListView.builder(
                            itemCount: equipos.length,
                            itemBuilder: (context, i) {
                              final equipo = equipos[i];
                              return ListTile(
                                selected: _equipo?.codigo == equipo.codigo,
                                leading: Icon(
                                  equipo.estado.icono,
                                  color: equipo.estado.colorPill,
                                ),
                                title: Text(
                                  '${equipo.codigo} · ${equipo.descripcion}',
                                ),
                                subtitle: Text(equipo.facultadNombre),
                                onTap: _guardando
                                    ? null
                                    : () => setState(() {
                                        _equipo = equipo;
                                        _tecnico = usuario?.esTecnico == true
                                            ? usuario!.username
                                            : null;
                                      }),
                              );
                            },
                          ),
                  ),
                ),
              ] else if (_equipo != null)
                Card(
                  child: ListTile(
                    title: Text(_equipo!.codigo),
                    subtitle: Text(_equipo!.descripcion),
                  ),
                ),
              const SizedBox(height: 12),
              if (usuario?.esAdmin == true)
                _SelectorTecnico(
                  facultadId: _equipo?.facultadId,
                  valor: _tecnico,
                  habilitado: !_guardando && _equipo != null,
                  onChanged: (valor) => setState(() => _tecnico = valor),
                ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Fecha de la intervención'),
                subtitle: Text(fechaApi(_fecha.toIso8601String())),
                trailing: const Icon(Icons.calendar_month_rounded),
                onTap: _guardando ? null : _elegirFecha,
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<TipoMantenimiento>(
                initialValue: _tipo,
                decoration: const InputDecoration(
                  labelText: 'Tipo de mantenimiento',
                ),
                items: [
                  for (final tipo in TipoMantenimiento.values)
                    DropdownMenuItem(value: tipo, child: Text(tipo.etiqueta)),
                ],
                onChanged: _guardando
                    ? null
                    : (valor) {
                        if (valor != null) setState(() => _tipo = valor);
                      },
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _descripcionCtrl,
                enabled: !_guardando,
                minLines: 3,
                maxLines: 6,
                decoration: const InputDecoration(
                  labelText: 'Descripción del trabajo *',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _observacionesCtrl,
                enabled: !_guardando,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Observaciones',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<EstadoEquipo>(
                initialValue: _resultado,
                decoration: const InputDecoration(
                  labelText: 'Resultado / estado del equipo',
                ),
                items: [
                  for (final estado in EstadoEquipo.values)
                    if (usuario?.esAdmin == true ||
                        estado != EstadoEquipo.dadoDeBaja)
                      DropdownMenuItem(
                        value: estado,
                        child: Text(estado.etiqueta),
                      ),
                ],
                onChanged: _guardando
                    ? null
                    : (valor) {
                        if (valor != null) setState(() => _resultado = valor);
                      },
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: const TextStyle(color: ctPeligro, fontSize: 12.5),
                ),
              ],
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: _guardando ? null : _guardar,
                icon: _guardando
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_rounded),
                label: Text(
                  _guardando ? 'Guardando…' : 'Registrar intervención',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SelectorTecnico extends ConsumerWidget {
  const _SelectorTecnico({
    required this.facultadId,
    required this.valor,
    required this.habilitado,
    required this.onChanged,
  });

  final int? facultadId;
  final String? valor;
  final bool habilitado;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final consulta = TecnicosConsulta(
      facultadId: facultadId,
      tamanoPagina: 100,
    );
    final tecnicosAsync = ref.watch(tecnicosProvider(consulta));
    final tecnicos = tecnicosAsync.valueOrNull ?? const <UsuarioApp>[];
    final seleccionado = tecnicos.any((tecnico) => tecnico.username == valor)
        ? valor
        : null;
    return tecnicosAsync.when(
      loading: () =>
          const Padding(padding: EdgeInsets.all(12), child: CargandoVista()),
      error: (error, _) => ErrorVista(
        mensaje: mensajeDeError(error),
        onReintentar: () => ref.invalidate(tecnicosProvider(consulta)),
      ),
      data: (_) => DropdownButtonFormField<String>(
        key: ValueKey('$facultadId-$seleccionado'),
        initialValue: seleccionado,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Técnico responsable *'),
        items: [
          for (final tecnico in tecnicos)
            DropdownMenuItem(
              value: tecnico.username,
              child: Text(
                '${tecnico.nombre} (@${tecnico.username})',
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: habilitado ? onChanged : null,
      ),
    );
  }
}
