import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/network/api_response.dart';
import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/features/auth/data/auth_repository.dart';
import 'package:ticontrol_flutter/features/catalogos/data/catalogos_repository.dart';
import 'package:ticontrol_flutter/features/equipos/data/equipos_repository.dart';
import 'package:ticontrol_flutter/features/equipos/presentation/equipo_form_screen.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';
import 'package:ticontrol_flutter/shared/widgets/widgets.dart';

/// Inventario de equipos con búsqueda y filtro por estado.
class EquiposScreen extends ConsumerStatefulWidget {
  const EquiposScreen({super.key});

  @override
  ConsumerState<EquiposScreen> createState() => _EquiposScreenState();
}

class _EquiposScreenState extends ConsumerState<EquiposScreen> {
  final _busquedaCtrl = TextEditingController();
  final _autoRefreshKey = GlobalKey<AutoRefreshState>();
  String _busqueda = '';
  int _pagina = 1;
  EstadoEquipo? _filtro;
  TipoEquipo? _tipo;
  int? _facultadId;
  bool _formularioAbierto = false;

  EquiposConsulta get _consulta => EquiposConsulta(
    filtro: EquiposFiltro(
      busqueda: _busqueda,
      estado: _filtro,
      tipo: _tipo,
      facultadId: _facultadId,
    ),
    pagina: _pagina,
  );

  Future<void> _refrescar() async {
    ref.invalidate(equiposProvider(_consulta));
    await ref.read(equiposProvider(_consulta).future);
  }

  void _cambiarPagina(int pagina) {
    setState(() => _pagina = pagina);
    _autoRefreshKey.currentState?.refreshNow();
  }

  Future<void> _abrirFormulario() async {
    setState(() => _formularioAbierto = true);
    final guardado = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => const EquipoFormScreen()));
    if (!mounted) return;
    setState(() => _formularioAbierto = false);
    if (guardado != true) return;
    ref.invalidate(equiposProvider);
    await _refrescar();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Equipo guardado correctamente.')),
    );
  }

  @override
  void dispose() {
    _busquedaCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final equiposAsync = ref.watch(equiposProvider(_consulta));
    final pagina = equiposAsync.valueOrNull;
    final esAdmin = ref.watch(authControllerProvider).user?.esAdmin == true;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Inventario de equipos',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ),
              if (esAdmin)
                FilledButton.icon(
                  onPressed: _abrirFormulario,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Nuevo equipo'),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: TextField(
            controller: _busquedaCtrl,
            onChanged: (v) => setState(() {
              _busqueda = v;
              _pagina = 1;
            }),
            decoration: InputDecoration(
              hintText: 'Buscar equipo…',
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
        ),
        SizedBox(
          height: 46,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            children: [
              _chipFiltro('Todos', null),
              for (final estado in EstadoEquipo.values)
                _chipFiltro(estado.etiqueta, estado),
            ],
          ),
        ),
        if (esAdmin) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                SizedBox(
                  width: 230,
                  child: DropdownButtonFormField<TipoEquipo>(
                    initialValue: _tipo,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Tipo de equipo',
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('Todos los tipos'),
                      ),
                      for (final tipo in TipoEquipo.values)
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
                SizedBox(
                  width: 260,
                  child: _FiltroFacultadEquipo(
                    valor: _facultadId,
                    onChanged: (valor) => setState(() {
                      _facultadId = valor;
                      _pagina = 1;
                    }),
                  ),
                ),
              ],
            ),
          ),
        ],
        Expanded(
          child: AutoRefresh(
            key: _autoRefreshKey,
            enabled: !_formularioAbierto,
            onRefresh: _refrescar,
            child: pagina != null
                ? _listado(pagina)
                : equiposAsync.when(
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

  Widget _listado(Pagina<Equipo> pagina) {
    final equipos = pagina.results;
    return RefreshIndicator(
      color: ctTurquesa,
      onRefresh: () =>
          _autoRefreshKey.currentState?.refreshNow() ?? _refrescar(),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        itemCount: equipos.length + 1,
        itemBuilder: (context, i) {
          if (equipos.isEmpty) {
            return const Padding(
              padding: EdgeInsets.only(top: 80),
              child: VacioVista(
                mensaje: 'No se encontraron equipos',
                icono: Icons.devices_other_rounded,
              ),
            );
          }
          if (i == equipos.length) {
            return BarraPaginacion(
              paginaActual: _pagina,
              total: pagina.count,
              tamanoPagina: _consulta.tamanoPagina,
              tieneAnterior: pagina.tieneAnterior,
              tieneSiguiente: pagina.tieneSiguiente,
              onCambiarPagina: _cambiarPagina,
            );
          }
          return _tarjetaEquipo(equipos[i]);
        },
      ),
    );
  }

  Widget _chipFiltro(String texto, EstadoEquipo? estado) {
    final activo = _filtro == estado;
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
          _filtro = estado;
          _pagina = 1;
        }),
      ),
    );
  }

  Widget _tarjetaEquipo(Equipo equipo) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () =>
            context.push('/equipo/${Uri.encodeComponent(equipo.codigo)}'),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: equipo.estado.colorPill.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  equipo.estado.icono,
                  color: equipo.estado.colorPill,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      equipo.codigo,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      equipo.descripcion,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: ctTextoSuave, fontSize: 12),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (equipo.serie.isNotEmpty) 'Serie: ${equipo.serie}',
                        if (equipo.facultadNombre.isNotEmpty)
                          equipo.facultadNombre,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: ctTextoMudo, fontSize: 11),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  PillEstado(estado: equipo.estado),
                  const SizedBox(height: 6),
                  const Icon(Icons.chevron_right_rounded, color: ctTextoMudo),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FiltroFacultadEquipo extends ConsumerWidget {
  const _FiltroFacultadEquipo({required this.valor, required this.onChanged});

  final int? valor;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const consulta = FacultadesConsulta(tamanoPagina: 100);
    final async = ref.watch(facultadesProvider(consulta));
    final valores = async.valueOrNull?.results ?? const <FacultadResumen>[];
    final seleccionado = valores.any((item) => item.id == valor) ? valor : null;
    return DropdownButtonFormField<int>(
      key: ValueKey('equipo-facultad-$seleccionado'),
      initialValue: seleccionado,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Facultad', isDense: true),
      items: [
        const DropdownMenuItem(
          value: null,
          child: Text('Todas las facultades'),
        ),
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
