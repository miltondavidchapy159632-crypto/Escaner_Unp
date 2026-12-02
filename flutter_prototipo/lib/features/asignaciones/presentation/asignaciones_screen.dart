import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/network/api_response.dart';
import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/features/asignaciones/data/asignaciones_repository.dart';
import 'package:ticontrol_flutter/features/auth/data/auth_repository.dart';
import 'package:ticontrol_flutter/features/equipos/data/equipos_repository.dart';
import 'package:ticontrol_flutter/features/usuarios/data/usuarios_repository.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';
import 'package:ticontrol_flutter/shared/widgets/widgets.dart';

/// Asignaciones (solo admin): historial con estado activa/devuelta.
class AsignacionesScreen extends ConsumerStatefulWidget {
  const AsignacionesScreen({super.key});

  @override
  ConsumerState<AsignacionesScreen> createState() => _AsignacionesScreenState();
}

class _AsignacionesScreenState extends ConsumerState<AsignacionesScreen> {
  final _autoRefreshKey = GlobalKey<AutoRefreshState>();
  bool _soloActivas = false;
  bool _formularioAbierto = false;
  int _pagina = 1;

  AsignacionesConsulta get _consulta =>
      AsignacionesConsulta(pagina: _pagina, soloActivas: _soloActivas);

  Future<void> _abrirFormulario() async {
    setState(() => _formularioAbierto = true);
    final creada = await showDialog<bool>(
      context: context,
      builder: (context) => const _FormularioAsignacion(),
    );
    if (!mounted) return;
    setState(() => _formularioAbierto = false);
    if (creada != true) return;

    ref.invalidate(asignacionesProvider);
    ref.invalidate(equiposProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Asignación registrada correctamente.')),
    );
  }

  Future<void> _refrescar() async {
    ref.invalidate(asignacionesProvider(_consulta));
    await ref.read(asignacionesProvider(_consulta).future);
  }

  void _cambiarPagina(int pagina) {
    setState(() => _pagina = pagina);
    _autoRefreshKey.currentState?.refreshNow();
  }

  @override
  Widget build(BuildContext context) {
    final asignacionesAsync = ref.watch(asignacionesProvider(_consulta));
    final pagina = asignacionesAsync.valueOrNull;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
          child: Wrap(
            spacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                'Asignación de equipos',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              FilterChip(
                label: const Text(
                  'Solo activas',
                  style: TextStyle(fontSize: 12),
                ),
                selected: _soloActivas,
                showCheckmark: false,
                backgroundColor: ctSuperficie,
                selectedColor: ctTurquesa,
                side: BorderSide(color: _soloActivas ? ctTurquesa : ctBorde),
                onSelected: (v) => setState(() {
                  _soloActivas = v;
                  _pagina = 1;
                }),
              ),
              OutlinedButton.icon(
                onPressed: _abrirFormulario,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Nueva asignación'),
              ),
            ],
          ),
        ),
        Expanded(
          child: AutoRefresh(
            key: _autoRefreshKey,
            enabled: !_formularioAbierto,
            onRefresh: _refrescar,
            child: pagina != null
                ? _listado(pagina)
                : asignacionesAsync.when(
                    loading: () => const CargandoVista(),
                    error: (error, _) => ErrorVista(
                      mensaje: mensajeDeError(error),
                      onReintentar: _refrescar,
                    ),
                    data: (_) => const SizedBox(),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _listado(Pagina<Asignacion> pagina) {
    final asignaciones = pagina.results;
    return RefreshIndicator(
      color: ctTurquesa,
      onRefresh: () =>
          _autoRefreshKey.currentState?.refreshNow() ?? _refrescar(),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
        itemCount: asignaciones.length + 1,
        itemBuilder: (context, i) {
          if (asignaciones.isEmpty) {
            return const Padding(
              padding: EdgeInsets.only(top: 80),
              child: VacioVista(
                mensaje: 'No hay asignaciones para mostrar',
                icono: Icons.swap_horiz_rounded,
              ),
            );
          }
          if (i == asignaciones.length) {
            return BarraPaginacion(
              paginaActual: _pagina,
              total: pagina.count,
              tamanoPagina: _consulta.tamanoPagina,
              tieneAnterior: pagina.tieneAnterior,
              tieneSiguiente: pagina.tieneSiguiente,
              onCambiarPagina: _cambiarPagina,
            );
          }
          return _tarjeta(asignaciones[i]);
        },
      ),
    );
  }

  Widget _tarjeta(Asignacion asignacion) {
    final nombre = asignacion.responsable.isEmpty
        ? 'Responsable no disponible'
        : asignacion.responsable;
    final historico = asignacion.responsableId == null
        ? ' · histórico sin cuenta'
        : '';

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => context.push('/asignacion/${asignacion.id}'),
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color:
                      (asignacion.activa ? ctTurquesa : const Color(0xFF94A3B8))
                          .withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  asignacion.activa
                      ? Icons.swap_horiz_rounded
                      : Icons.archive_outlined,
                  size: 20,
                  color: asignacion.activa
                      ? ctTurquesa
                      : const Color(0xFF94A3B8),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      asignacion.equipoCodigo,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$nombre$historico',
                      style: const TextStyle(color: ctTextoSuave, fontSize: 12),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      asignacion.activa
                          ? 'Entrega ${asignacion.fechaEntrega} · prevista ${asignacion.fechaPrevista ?? 'sin fecha'}'
                          : 'Devuelto el ${asignacion.fechaDevolucion ?? '—'}',
                      style: const TextStyle(
                        color: ctTextoMudo,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              PillAsignacion(activa: asignacion.activa),
            ],
          ),
        ),
      ),
    );
  }
}

class _FormularioAsignacion extends ConsumerStatefulWidget {
  const _FormularioAsignacion();

  @override
  ConsumerState<_FormularioAsignacion> createState() =>
      _FormularioAsignacionState();
}

class _FormularioAsignacionState extends ConsumerState<_FormularioAsignacion> {
  final _busquedaController = TextEditingController();
  final _obsEntregaController = TextEditingController();
  String? _equipoCodigo;
  int? _responsableId;
  String _busqueda = '';
  DateTime _fechaEntrega = DateTime.now();
  DateTime? _fechaPrevista;
  bool _guardando = false;
  String? _error;

  EquiposDisponiblesConsulta get _filtroEquipos =>
      EquiposDisponiblesConsulta(busqueda: _busqueda, tamanoPagina: 100);

  Equipo? get _equipo {
    final codigo = _equipoCodigo;
    if (codigo == null) return null;
    final equipos =
        ref
            .read(equiposDisponiblesProvider(_filtroEquipos))
            .valueOrNull
            ?.results ??
        const <Equipo>[];
    for (final equipo in equipos) {
      if (equipo.codigo == codigo) return equipo;
    }
    return null;
  }

  @override
  void dispose() {
    _busquedaController.dispose();
    _obsEntregaController.dispose();
    super.dispose();
  }

  Future<void> _elegirFecha({required bool entrega}) async {
    final actual = entrega ? _fechaEntrega : _fechaPrevista ?? _fechaEntrega;
    final seleccionada = await showDatePicker(
      context: context,
      initialDate: actual,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (seleccionada == null || !mounted) return;
    setState(() {
      if (entrega) {
        _fechaEntrega = seleccionada;
        if (_fechaPrevista != null && _fechaPrevista!.isBefore(seleccionada)) {
          _fechaPrevista = null;
        }
      } else {
        _fechaPrevista = seleccionada;
      }
      _error = null;
    });
  }

  Future<void> _guardar() async {
    final equipo = _equipo;
    final responsableId = _responsableId;
    if (equipo == null || responsableId == null) {
      setState(
        () => _error = 'Seleccione un equipo y un solicitante responsable.',
      );
      return;
    }
    final equipos =
        ref
            .read(equiposDisponiblesProvider(_filtroEquipos))
            .valueOrNull
            ?.results ??
        const <Equipo>[];
    final equipoDisponible = equipos.any(
      (candidato) => candidato.codigo == equipo.codigo,
    );
    if (!equipoDisponible) {
      setState(() => _error = 'El equipo ya no está disponible.');
      return;
    }
    final solicitantes =
        ref.read(solicitantesActivosProvider).valueOrNull ??
        const <UsuarioApp>[];
    final responsableValido = solicitantes.any(
      (usuario) =>
          usuario.id == responsableId &&
          solicitantePuedeResponsabilizar(usuario, equipo),
    );
    if (!responsableValido) {
      setState(
        () => _error = 'El solicitante debe estar activo y pertenecer a la facultad del equipo.',
      );
      return;
    }
    if (_fechaPrevista != null && _fechaPrevista!.isBefore(_fechaEntrega)) {
      setState(
        () => _error =
            'La devolución prevista no puede ser anterior a la entrega.',
      );
      return;
    }

    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      await ref
          .read(asignacionesRepositoryProvider)
          .crear(
            equipoCodigo: equipo.codigo,
            responsableId: responsableId,
            fechaEntrega: _fechaISO(_fechaEntrega),
            fechaPrevista: _fechaPrevista == null
                ? null
                : _fechaISO(_fechaPrevista!),
            obsEntrega: _obsEntregaController.text.trim(),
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

  static String _fechaISO(DateTime fecha) {
    final mes = fecha.month.toString().padLeft(2, '0');
    final dia = fecha.day.toString().padLeft(2, '0');
    return '${fecha.year}-$mes-$dia';
  }

  static String _fechaVisible(DateTime fecha) => _fechaISO(fecha);

  @override
  Widget build(BuildContext context) {
    final equiposAsync = ref.watch(equiposDisponiblesProvider(_filtroEquipos));
    final solicitantesAsync = ref.watch(solicitantesActivosProvider);

    return AlertDialog(
      title: const Text('Nueva asignación'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _busquedaController,
                enabled: !_guardando,
                decoration: const InputDecoration(
                  labelText: 'Buscar equipo disponible',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
                onChanged: (valor) => setState(() {
                  _busqueda = valor.trim();
                  _equipoCodigo = null;
                  _responsableId = null;
                }),
              ),
              const SizedBox(height: 12),
              equiposAsync.when(
                loading: () => const CargandoVista(),
                error: (error, _) => ErrorVista(
                  mensaje: mensajeDeError(error),
                  onReintentar: () {
                    ref.invalidate(equiposDisponiblesProvider(_filtroEquipos));
                    ref.invalidate(solicitantesActivosProvider);
                  },
                ),
                data: (todosLosEquipos) => solicitantesAsync.when(
                  loading: () => const CargandoVista(),
                  error: (error, _) => ErrorVista(
                    mensaje: mensajeDeError(error),
                    onReintentar: () {
                      ref.invalidate(
                        equiposDisponiblesProvider(_filtroEquipos),
                      );
                      ref.invalidate(solicitantesActivosProvider);
                    },
                  ),
                  data: (solicitantes) {
                    final equipos = todosLosEquipos.results;
                    final equipo = _equipo;
                    final responsables = equipo == null
                        ? const <UsuarioApp>[]
                        : solicitantes
                              .where(
                                (usuario) => solicitantePuedeResponsabilizar(
                                  usuario,
                                  equipo,
                                ),
                              )
                              .toList();
                    final responsableSeleccionado =
                        responsables.any(
                          (usuario) => usuario.id == _responsableId,
                        )
                        ? _responsableId
                        : null;

                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DropdownButtonFormField<String>(
                          initialValue: _equipoCodigo,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Equipo disponible',
                            prefixIcon: Icon(Icons.devices_rounded),
                          ),
                          items: [
                            for (final equipo in equipos)
                              DropdownMenuItem(
                                value: equipo.codigo,
                                child: Text(
                                  '${equipo.codigo} · ${equipo.descripcion}',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: _guardando
                              ? null
                              : (codigo) => setState(() {
                                  _equipoCodigo = codigo;
                                  _responsableId = null;
                                  _error = null;
                                }),
                        ),
                        if (equipos.isEmpty)
                          const Padding(
                            padding: EdgeInsets.only(top: 10),
                            child: Text(
                              'No hay equipos operativos disponibles.',
                              style: TextStyle(color: ctAviso, fontSize: 12),
                            ),
                          ),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<int>(
                          key: ValueKey(
                            '$_equipoCodigo-$responsableSeleccionado',
                          ),
                          initialValue: responsableSeleccionado,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Solicitante responsable',
                            prefixIcon: Icon(Icons.person_outline_rounded),
                          ),
                          items: [
                            for (final usuario in responsables)
                              DropdownMenuItem(
                                value: usuario.id,
                                child: Text(
                                  '${usuario.nombre} (@${usuario.username})',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: _guardando
                              ? null
                              : (id) => setState(() {
                                  _responsableId = id;
                                  _error = null;
                                }),
                        ),
                        if (equipo != null && responsables.isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Text(
                              equipo.facultadNombre.isEmpty
                                  ? 'El equipo no tiene facultad asignada.'
                                  : 'No hay solicitantes activos en ${equipo.facultadNombre}.',
                              style: const TextStyle(
                                color: ctAviso,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        const SizedBox(height: 14),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Fecha de entrega'),
                          subtitle: Text(_fechaVisible(_fechaEntrega)),
                          trailing: const Icon(Icons.calendar_month_rounded),
                          onTap: _guardando
                              ? null
                              : () => _elegirFecha(entrega: true),
                        ),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Devolución prevista (opcional)'),
                          subtitle: Text(
                            _fechaPrevista == null
                                ? 'Sin fecha'
                                : _fechaVisible(_fechaPrevista!),
                          ),
                          trailing: const Icon(Icons.calendar_month_rounded),
                          onTap: _guardando
                              ? null
                              : () => _elegirFecha(entrega: false),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _obsEntregaController,
                          enabled: !_guardando,
                          minLines: 2,
                          maxLines: 4,
                          decoration: const InputDecoration(
                            labelText: 'Observaciones de entrega (opcional)',
                            alignLabelWithHint: true,
                          ),
                        ),
                        if (_error != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              _error!,
                              style: const TextStyle(
                                color: ctPeligro,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _guardando ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _guardando ? null : _guardar,
          child: Text(_guardando ? 'Guardando…' : 'Guardar asignación'),
        ),
      ],
    );
  }
}
