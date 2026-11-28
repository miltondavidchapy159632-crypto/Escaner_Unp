import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/features/equipos/data/equipos_repository.dart';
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
  String _busqueda = '';
  EstadoEquipo? _filtro;

  EquiposFiltro get _filtroActual =>
      EquiposFiltro(busqueda: _busqueda, estado: _filtro);

  @override
  void dispose() {
    _busquedaCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final equiposAsync = ref.watch(equiposProvider(_filtroActual));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: TextField(
            controller: _busquedaCtrl,
            onChanged: (v) => setState(() => _busqueda = v),
            decoration: InputDecoration(
              hintText: 'Buscar equipo…',
              prefixIcon: const Icon(Icons.search_rounded, color: ctTextoMudo),
              suffixIcon: _busqueda.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close_rounded,
                          size: 18, color: ctTextoMudo),
                      onPressed: () {
                        _busquedaCtrl.clear();
                        setState(() => _busqueda = '');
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
        Expanded(
          child: equiposAsync.when(
            loading: () => const CargandoVista(),
            error: (error, _) => ErrorVista(
              mensaje: error.toString(),
              onReintentar: () => ref.invalidate(equiposProvider(_filtroActual)),
            ),
            data: (equipos) {
              if (equipos.isEmpty) {
                return RefreshIndicator(
                  color: ctTurquesa,
                  onRefresh: () async {
                    ref.invalidate(equiposProvider(_filtroActual));
                    await ref.read(equiposProvider(_filtroActual).future);
                  },
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: const [
                      SizedBox(height: 80),
                      VacioVista(
                        mensaje: 'No se encontraron equipos',
                        icono: Icons.devices_other_rounded,
                      ),
                    ],
                  ),
                );
              }

              return RefreshIndicator(
                color: ctTurquesa,
                onRefresh: () async {
                  ref.invalidate(equiposProvider(_filtroActual));
                  await ref.read(equiposProvider(_filtroActual).future);
                },
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  itemCount: equipos.length,
                  itemBuilder: (context, i) => _tarjetaEquipo(equipos[i]),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _chipFiltro(String texto, EstadoEquipo? estado) {
    final activo = _filtro == estado;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(texto,
            style: TextStyle(
                fontSize: 12,
                color: activo ? const Color(0xFF04241F) : ctTextoSuave)),
        selected: activo,
        showCheckmark: false,
        backgroundColor: ctSuperficie,
        selectedColor: ctTurquesa,
        side: BorderSide(color: activo ? ctTurquesa : ctBorde),
        onSelected: (_) => setState(() => _filtro = estado),
      ),
    );
  }

  Widget _tarjetaEquipo(Equipo equipo) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => context.push(
          '/equipo/${Uri.encodeComponent(equipo.codigo)}',
        ),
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
                child: Icon(equipo.estado.icono,
                    color: equipo.estado.colorPill, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      equipo.codigo,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 14),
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
