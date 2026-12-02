import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/network/api_response.dart';
import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/features/asignaciones/data/asignaciones_repository.dart';
import 'package:ticontrol_flutter/features/auth/data/auth_repository.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';
import 'package:ticontrol_flutter/shared/widgets/widgets.dart';

class MisEquiposScreen extends ConsumerStatefulWidget {
  const MisEquiposScreen({super.key});

  @override
  ConsumerState<MisEquiposScreen> createState() => _MisEquiposScreenState();
}

class _MisEquiposScreenState extends ConsumerState<MisEquiposScreen> {
  final _busquedaCtrl = TextEditingController();
  final _autoRefreshKey = GlobalKey<AutoRefreshState>();
  String _busqueda = '';
  int _pagina = 1;

  MisEquiposConsulta get _consulta =>
      MisEquiposConsulta(busqueda: _busqueda, pagina: _pagina);

  @override
  void dispose() {
    _busquedaCtrl.dispose();
    super.dispose();
  }

  Future<void> _refrescar() async {
    ref.invalidate(misEquiposProvider(_consulta));
    await ref.read(misEquiposProvider(_consulta).future);
  }

  void _cambiarPagina(int pagina) {
    setState(() => _pagina = pagina);
    _autoRefreshKey.currentState?.refreshNow();
  }

  @override
  Widget build(BuildContext context) {
    final asignacionesAsync = ref.watch(misEquiposProvider(_consulta));
    final pagina = asignacionesAsync.valueOrNull;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: TextField(
            controller: _busquedaCtrl,
            onChanged: (valor) => setState(() {
              _busqueda = valor;
              _pagina = 1;
            }),
            decoration: InputDecoration(
              hintText: 'Buscar entre mis equipos…',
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
        Expanded(
          child: AutoRefresh(
            key: _autoRefreshKey,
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
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        itemCount: asignaciones.length + 1,
        itemBuilder: (context, indice) {
          if (asignaciones.isEmpty) {
            return const Padding(
              padding: EdgeInsets.only(top: 80),
              child: VacioVista(
                mensaje: 'No tienes equipos asignados',
                icono: Icons.inventory_2_outlined,
              ),
            );
          }
          if (indice == asignaciones.length) {
            return BarraPaginacion(
              paginaActual: _pagina,
              total: pagina.count,
              tamanoPagina: _consulta.tamanoPagina,
              tieneAnterior: pagina.tieneAnterior,
              tieneSiguiente: pagina.tieneSiguiente,
              onCambiarPagina: _cambiarPagina,
            );
          }
          return _tarjeta(asignaciones[indice]);
        },
      ),
    );
  }

  Widget _tarjeta(Asignacion asignacion) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => context.push(
          '/equipo/${Uri.encodeComponent(asignacion.equipoCodigo)}',
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: ctTurquesa.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.devices_rounded,
                  color: ctTurquesa,
                  size: 22,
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
                        fontSize: 14,
                      ),
                    ),
                    if (asignacion.equipoDescripcion.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        asignacion.equipoDescripcion,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: ctTextoSuave,
                          fontSize: 12,
                        ),
                      ),
                    ],
                    const SizedBox(height: 2),
                    Text(
                      'Entrega ${asignacion.fechaEntrega}'
                      '${asignacion.fechaPrevista == null ? '' : ' · prevista ${asignacion.fechaPrevista}'}',
                      style: const TextStyle(color: ctTextoMudo, fontSize: 11),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right_rounded, color: ctTextoMudo),
            ],
          ),
        ),
      ),
    );
  }
}
