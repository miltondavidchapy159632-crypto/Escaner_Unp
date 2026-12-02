import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/network/api_response.dart';
import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/features/auth/data/auth_repository.dart';
import 'package:ticontrol_flutter/features/catalogos/data/catalogos_repository.dart';
import 'package:ticontrol_flutter/features/dashboard/data/dashboard_repository.dart';
import 'package:ticontrol_flutter/features/equipos/data/equipos_repository.dart';
import 'package:ticontrol_flutter/features/solicitudes/data/solicitudes_repository.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';
import 'package:ticontrol_flutter/shared/widgets/widgets.dart';

/// Pantalla de solicitudes de soporte y seguimiento por rol.
class SolicitudesScreen extends ConsumerStatefulWidget {
  const SolicitudesScreen({super.key});

  @override
  ConsumerState<SolicitudesScreen> createState() => _SolicitudesScreenState();
}

class _SolicitudesScreenState extends ConsumerState<SolicitudesScreen> {
  final _busquedaCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _autoRefreshKey = GlobalKey<AutoRefreshState>();
  String _busqueda = '';
  EstadoSolicitud? _estado;
  PrioridadSolicitud? _prioridad;
  String? _tecnico;
  int? _facultadId;
  int _pagina = 1;
  bool _formularioAbierto = false;

  SolicitudesConsulta get _consulta => SolicitudesConsulta(
    busqueda: _busqueda,
    estado: _estado,
    prioridad: _prioridad,
    tecnico: _tecnico,
    facultadId: _facultadId,
    pagina: _pagina,
  );

  bool get _puedeCrear {
    final rol = ref.read(authControllerProvider).user?.rol;
    return rol == RolUsuario.solicitante || rol == RolUsuario.admin;
  }

  @override
  void dispose() {
    _busquedaCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _refrescar() async {
    ref.invalidate(solicitudesProvider(_consulta));
    await ref.read(solicitudesProvider(_consulta).future);
  }

  void _cambiarPagina(int pagina) {
    setState(() => _pagina = pagina);
    if (_scrollCtrl.hasClients) _scrollCtrl.jumpTo(0);
    _autoRefreshKey.currentState?.refreshNow();
  }

  Future<void> _abrirFormulario() async {
    setState(() => _formularioAbierto = true);
    final creada = await showDialog<bool>(
      context: context,
      builder: (context) => const _FormularioSolicitud(),
    );
    if (!mounted) return;
    setState(() => _formularioAbierto = false);
    if (creada != true) return;

    ref.invalidate(solicitudesProvider);
    ref.invalidate(dashboardStatsProvider);
    await _refrescar();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Solicitud registrada correctamente.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final usuario = ref.watch(authControllerProvider).user;
    final solicitudesAsync = ref.watch(solicitudesProvider(_consulta));
    final pagina = solicitudesAsync.valueOrNull;

    return AutoRefresh(
      key: _autoRefreshKey,
      enabled: !_formularioAbierto,
      onRefresh: _refrescar,
      child: pagina != null
          ? _contenido(context, usuario, pagina)
          : solicitudesAsync.when(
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
    UsuarioApp? usuario,
    Pagina<SolicitudMantenimiento> pagina,
  ) {
    final solicitudes = pagina.results;
    return RefreshIndicator(
      color: ctTurquesa,
      onRefresh: () =>
          _autoRefreshKey.currentState?.refreshNow() ?? _refrescar(),
      child: ListView(
        controller: _scrollCtrl,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  usuario?.rol == RolUsuario.solicitante
                      ? 'Mis solicitudes de soporte'
                      : 'Bandeja de solicitudes',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              if (_puedeCrear)
                OutlinedButton.icon(
                  onPressed: _abrirFormulario,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Nueva solicitud'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _busquedaCtrl,
            onChanged: (valor) => setState(() {
              _busqueda = valor;
              _pagina = 1;
            }),
            decoration: InputDecoration(
              hintText: 'Buscar por equipo, falla o solicitante…',
              prefixIcon: const Icon(Icons.search_rounded, color: ctTextoMudo),
              suffixIcon: _busqueda.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: ctTextoMudo,
                      ),
                      onPressed: () {
                        _busquedaCtrl.clear();
                        setState(() {
                          _busqueda = '';
                          _pagina = 1;
                        });
                      },
                    ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 42,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _chipFiltro('Todos', null),
                for (final estado in EstadoSolicitud.values)
                  _chipFiltro(estado.etiqueta, estado),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              SizedBox(
                width: 180,
                child: DropdownButtonFormField<PrioridadSolicitud>(
                  initialValue: _prioridad,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Prioridad',
                    isDense: true,
                  ),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Todas')),
                    for (final prioridad in PrioridadSolicitud.values)
                      DropdownMenuItem(
                        value: prioridad,
                        child: Text(prioridad.etiqueta),
                      ),
                  ],
                  onChanged: (valor) => setState(() {
                    _prioridad = valor;
                    _pagina = 1;
                  }),
                ),
              ),
              if (usuario?.esAdmin == true) ...[
                SizedBox(
                  width: 220,
                  child: _FiltroTecnicoSolicitud(
                    valor: _tecnico,
                    onChanged: (valor) => setState(() {
                      _tecnico = valor;
                      _pagina = 1;
                    }),
                  ),
                ),
                SizedBox(
                  width: 230,
                  child: _FiltroFacultadSolicitud(
                    valor: _facultadId,
                    onChanged: (valor) => setState(() {
                      _facultadId = valor;
                      _pagina = 1;
                    }),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          if (solicitudes.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text('No hay solicitudes para mostrar.'),
              ),
            )
          else
            for (final solicitud in solicitudes)
              Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => context.push('/solicitud/${solicitud.id}'),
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
                    trailing: const Icon(
                      Icons.chevron_right_rounded,
                      color: ctTextoMudo,
                    ),
                  ),
                ),
              ),
          BarraPaginacion(
            paginaActual: _pagina,
            total: pagina.count,
            tamanoPagina: _consulta.tamanoPagina,
            tieneAnterior: pagina.tieneAnterior,
            tieneSiguiente: pagina.tieneSiguiente,
            onCambiarPagina: _cambiarPagina,
          ),
        ],
      ),
    );
  }

  Widget _chipFiltro(String texto, EstadoSolicitud? estado) {
    final activo = _estado == estado;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(
          texto,
          style: TextStyle(
            fontSize: 12,
            color: activo ? const Color(0xFF04241F) : ctTextoSuave,
          ),
        ),
        selected: activo,
        showCheckmark: false,
        backgroundColor: ctSuperficie,
        selectedColor: ctTurquesa,
        side: BorderSide(color: activo ? ctTurquesa : ctBorde),
        onSelected: (_) => setState(() {
          _estado = estado;
          _pagina = 1;
        }),
      ),
    );
  }
}

class _FiltroTecnicoSolicitud extends ConsumerWidget {
  const _FiltroTecnicoSolicitud({required this.valor, required this.onChanged});

  final String? valor;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const consulta = TecnicosConsulta(tamanoPagina: 100);
    final async = ref.watch(tecnicosProvider(consulta));
    final valores = async.valueOrNull ?? const <UsuarioApp>[];
    final seleccionado = valores.any((item) => item.username == valor)
        ? valor
        : null;
    return DropdownButtonFormField<String>(
      key: ValueKey('solicitud-tecnico-$seleccionado'),
      initialValue: seleccionado,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Técnico', isDense: true),
      items: [
        const DropdownMenuItem(value: null, child: Text('Todos')),
        for (final tecnico in valores)
          DropdownMenuItem(
            value: tecnico.username,
            child: Text(tecnico.nombre, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: onChanged,
    );
  }
}

class _FiltroFacultadSolicitud extends ConsumerWidget {
  const _FiltroFacultadSolicitud({
    required this.valor,
    required this.onChanged,
  });

  final int? valor;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const consulta = FacultadesConsulta(tamanoPagina: 100);
    final async = ref.watch(facultadesProvider(consulta));
    final valores = async.valueOrNull?.results ?? const <FacultadResumen>[];
    final seleccionado = valores.any((item) => item.id == valor) ? valor : null;
    return DropdownButtonFormField<int>(
      key: ValueKey('solicitud-facultad-$seleccionado'),
      initialValue: seleccionado,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Facultad', isDense: true),
      items: [
        const DropdownMenuItem(value: null, child: Text('Todas')),
        for (final facultad in valores)
          DropdownMenuItem(
            value: facultad.id,
            child: Text(facultad.nombre, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: onChanged,
    );
  }
}

class _FormularioSolicitud extends ConsumerStatefulWidget {
  const _FormularioSolicitud();

  @override
  ConsumerState<_FormularioSolicitud> createState() =>
      _FormularioSolicitudState();
}

class _FormularioSolicitudState extends ConsumerState<_FormularioSolicitud> {
  final _busquedaCtrl = TextEditingController();
  final _descripcionCtrl = TextEditingController();
  String _busqueda = '';
  Equipo? _equipo;
  PrioridadSolicitud _prioridad = PrioridadSolicitud.media;
  bool _guardando = false;
  String? _error;

  EquiposConsulta get _consultaEquipos => EquiposConsulta(
    filtro: EquiposFiltro(busqueda: _busqueda),
    tamanoPagina: 100,
  );

  @override
  void dispose() {
    _busquedaCtrl.dispose();
    _descripcionCtrl.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final equipo = _equipo;
    final descripcion = _descripcionCtrl.text.trim();
    if (equipo == null || descripcion.isEmpty) {
      setState(
        () => _error = 'Seleccione un equipo y describa la falla encontrada.',
      );
      return;
    }
    if (equipo.estado == EstadoEquipo.dadoDeBaja) {
      setState(
        () => _error = 'El equipo está dado de baja y no admite solicitudes.',
      );
      return;
    }

    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      await ref
          .read(solicitudesRepositoryProvider)
          .crear(
            equipoCodigo: equipo.codigo,
            descripcion: descripcion,
            prioridad: _prioridad,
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
    final equiposAsync = ref.watch(equiposProvider(_consultaEquipos));
    final equipos = (equiposAsync.valueOrNull?.results ?? const <Equipo>[])
        .where((equipo) => equipo.estado != EstadoEquipo.dadoDeBaja)
        .toList(growable: false);

    return AlertDialog(
      title: const Text('Nueva solicitud de soporte'),
      content: SizedBox(
        width: 620,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Busque y seleccione el equipo que presenta la falla.',
                style: TextStyle(color: ctTextoSuave, fontSize: 12),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _busquedaCtrl,
                enabled: !_guardando,
                onChanged: (valor) => setState(() => _busqueda = valor),
                decoration: const InputDecoration(
                  labelText: 'Buscar equipo',
                  hintText: 'Código, marca, modelo o serie',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
              const SizedBox(height: 8),
              if (_equipo != null)
                Card(
                  color: ctTurquesa.withValues(alpha: 0.08),
                  child: ListTile(
                    leading: const Icon(
                      Icons.check_circle_rounded,
                      color: ctTurquesa,
                    ),
                    title: Text(_equipo!.codigo),
                    subtitle: Text(_equipo!.descripcion),
                    trailing: IconButton(
                      tooltip: 'Cambiar equipo',
                      onPressed: _guardando
                          ? null
                          : () => setState(() => _equipo = null),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ),
                ),
              SizedBox(
                height: 220,
                child: equiposAsync.when(
                  loading: () => const CargandoVista(),
                  error: (error, _) => ErrorVista(
                    mensaje: mensajeDeError(error),
                    onReintentar: () =>
                        ref.invalidate(equiposProvider(_consultaEquipos)),
                  ),
                  data: (_) => equipos.isEmpty
                      ? const Center(
                          child: Text(
                            'No se encontraron equipos disponibles.',
                            style: TextStyle(color: ctTextoMudo),
                          ),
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
                              subtitle: Text(
                                '${equipo.estado.etiqueta}'
                                '${equipo.facultadNombre.isEmpty ? '' : ' · ${equipo.facultadNombre}'}',
                              ),
                              onTap: _guardando
                                  ? null
                                  : () => setState(() {
                                      _equipo = equipo;
                                      _error = null;
                                    }),
                            );
                          },
                        ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _descripcionCtrl,
                enabled: !_guardando,
                minLines: 3,
                maxLines: 5,
                decoration: const InputDecoration(
                  labelText: 'Descripción de la falla *',
                  hintText: 'Explique qué sucede y desde cuándo…',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<PrioridadSolicitud>(
                initialValue: _prioridad,
                decoration: const InputDecoration(
                  labelText: 'Prioridad',
                  prefixIcon: Icon(Icons.flag_outlined),
                ),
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
                        if (valor != null) {
                          setState(() => _prioridad = valor);
                        }
                      },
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
          onPressed: _guardando ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _guardando ? null : _guardar,
          child: _guardando
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Registrar solicitud'),
        ),
      ],
    );
  }
}
