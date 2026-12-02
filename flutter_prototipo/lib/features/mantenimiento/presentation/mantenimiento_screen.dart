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
import 'package:ticontrol_flutter/features/mantenimiento/data/mantenimientos_repository.dart';
import 'package:ticontrol_flutter/features/mantenimiento/presentation/mantenimiento_form_screen.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';
import 'package:ticontrol_flutter/shared/widgets/widgets.dart';

class MantenimientoScreen extends ConsumerStatefulWidget {
  const MantenimientoScreen({super.key});

  @override
  ConsumerState<MantenimientoScreen> createState() =>
      _MantenimientoScreenState();
}

class _MantenimientoScreenState extends ConsumerState<MantenimientoScreen> {
  final _busquedaCtrl = TextEditingController();
  final _autoRefreshKey = GlobalKey<AutoRefreshState>();
  int _pagina = 1;
  String _busqueda = '';
  TipoMantenimiento? _tipo;
  EstadoEquipo? _resultado;
  String? _tecnico;
  int? _facultadId;
  bool _formularioAbierto = false;

  MantenimientosConsulta get _consulta => MantenimientosConsulta(
    busqueda: _busqueda,
    pagina: _pagina,
    tipo: _tipo,
    resultado: _resultado,
    tecnico: _tecnico,
    facultadId: _facultadId,
  );

  Future<void> _refrescar() async {
    ref.invalidate(mantenimientosProvider(_consulta));
    await ref.read(mantenimientosProvider(_consulta).future);
  }

  void _cambiarPagina(int pagina) => setState(() => _pagina = pagina);

  Future<void> _abrirFormulario() async {
    setState(() => _formularioAbierto = true);
    final creado = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const MantenimientoFormScreen()),
    );
    if (!mounted) return;
    setState(() => _formularioAbierto = false);
    if (creado != true) return;
    ref.invalidate(mantenimientosProvider);
    ref.invalidate(dashboardStatsProvider);
    ref.invalidate(equiposProvider);
    await _refrescar();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Intervención registrada correctamente.')),
    );
  }

  @override
  void dispose() {
    _busquedaCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final usuario = ref.watch(authControllerProvider).user;
    final registrosAsync = ref.watch(mantenimientosProvider(_consulta));
    final pagina = registrosAsync.valueOrNull;
    final esAdmin = usuario?.rol == RolUsuario.admin;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  esAdmin ? 'Mantenimiento técnico' : 'Mis mantenimientos',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: _abrirFormulario,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Registrar'),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            controller: _busquedaCtrl,
            onChanged: (valor) => setState(() {
              _busqueda = valor;
              _pagina = 1;
            }),
            decoration: const InputDecoration(
              hintText: 'Buscar por equipo, descripción o técnico…',
              prefixIcon: Icon(Icons.search_rounded, color: ctTextoMudo),
            ),
          ),
        ),
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            children: [
              SizedBox(
                width: 165,
                child: DropdownButtonFormField<TipoMantenimiento>(
                  initialValue: _tipo,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Tipo',
                    isDense: true,
                  ),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Todos')),
                    for (final tipo in TipoMantenimiento.values)
                      DropdownMenuItem(
                        value: tipo,
                        child: Text(
                          tipo.etiqueta,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (valor) => setState(() {
                    _tipo = valor;
                    _pagina = 1;
                  }),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 175,
                child: DropdownButtonFormField<EstadoEquipo>(
                  initialValue: _resultado,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Resultado',
                    isDense: true,
                  ),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Todos')),
                    for (final estado in EstadoEquipo.values)
                      DropdownMenuItem(
                        value: estado,
                        child: Text(
                          estado.etiqueta,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (valor) => setState(() {
                    _resultado = valor;
                    _pagina = 1;
                  }),
                ),
              ),
              if (esAdmin) ...[
                const SizedBox(width: 8),
                SizedBox(
                  width: 210,
                  child: _DropdownTecnicos(
                    valor: _tecnico,
                    onChanged: (valor) => setState(() {
                      _tecnico = valor;
                      _pagina = 1;
                    }),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 210,
                  child: _DropdownFacultades(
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
        ),
        Expanded(
          child: AutoRefresh(
            key: _autoRefreshKey,
            enabled: !_formularioAbierto,
            onRefresh: _refrescar,
            child: pagina != null
                ? _listado(pagina)
                : registrosAsync.when(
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

  Widget _listado(Pagina<Mantenimiento> pagina) {
    final registros = pagina.results;
    return RefreshIndicator(
      color: ctTurquesa,
      onRefresh: () =>
          _autoRefreshKey.currentState?.refreshNow() ?? _refrescar(),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
        itemCount: registros.length + 1,
        itemBuilder: (context, i) {
          if (registros.isEmpty) {
            return const Padding(
              padding: EdgeInsets.only(top: 60),
              child: VacioVista(
                mensaje: 'No hay intervenciones para estos filtros',
                icono: Icons.build_circle_outlined,
              ),
            );
          }
          if (i == registros.length) {
            return BarraPaginacion(
              paginaActual: _pagina,
              total: pagina.count,
              tamanoPagina: _consulta.tamanoPagina,
              tieneAnterior: pagina.tieneAnterior,
              tieneSiguiente: pagina.tieneSiguiente,
              onCambiarPagina: _cambiarPagina,
            );
          }
          return _tarjeta(registros[i]);
        },
      ),
    );
  }

  Widget _tarjeta(Mantenimiento mantenimiento) => Card(
    margin: const EdgeInsets.only(bottom: 10),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => context.push('/mantenimiento/${mantenimiento.id}'),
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
    ),
  );
}

class _DropdownTecnicos extends ConsumerWidget {
  const _DropdownTecnicos({required this.valor, required this.onChanged});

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
      key: ValueKey('tecnico-$seleccionado'),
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

class _DropdownFacultades extends ConsumerWidget {
  const _DropdownFacultades({required this.valor, required this.onChanged});

  final int? valor;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const consulta = FacultadesConsulta(tamanoPagina: 100);
    final async = ref.watch(facultadesProvider(consulta));
    final valores = async.valueOrNull?.results ?? const <FacultadResumen>[];
    final seleccionado = valores.any((item) => item.id == valor) ? valor : null;
    return DropdownButtonFormField<int>(
      key: ValueKey('facultad-$seleccionado'),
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
