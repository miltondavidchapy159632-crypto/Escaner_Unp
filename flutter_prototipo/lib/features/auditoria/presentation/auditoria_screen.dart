import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/features/auditoria/data/auditoria_repository.dart';
import 'package:ticontrol_flutter/features/auditoria/domain/auditoria_datos.dart';
import 'package:ticontrol_flutter/features/auditoria/domain/evento_auditoria.dart';
import 'package:ticontrol_flutter/features/auditoria/presentation/usuarios_auditoria_screen.dart';
import 'package:ticontrol_flutter/features/auth/data/auth_repository.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';
import 'package:ticontrol_flutter/shared/widgets/widgets.dart';

class AuditoriaScreen extends ConsumerStatefulWidget {
  const AuditoriaScreen({super.key});

  @override
  ConsumerState<AuditoriaScreen> createState() => _AuditoriaScreenState();
}

class _AuditoriaScreenState extends ConsumerState<AuditoriaScreen> {
  final _autoRefreshKey = GlobalKey<AutoRefreshState>();
  final _usuarioCtrl = TextEditingController();
  final _accionCtrl = TextEditingController();
  int _pagina = 1;
  String _usuario = '';
  String _accion = '';
  String? _modulo;
  DateTime? _desde;
  DateTime? _hasta;

  AuditoriaConsulta get _consulta => AuditoriaConsulta(
    pagina: _pagina,
    modulo: _modulo,
    usuario: _usuario,
    accion: _accion,
    desde: _desde == null ? null : fechaApi(_desde!.toIso8601String()),
    hasta: _hasta == null ? null : fechaApi(_hasta!.toIso8601String()),
  );

  @override
  void dispose() {
    _usuarioCtrl.dispose();
    _accionCtrl.dispose();
    super.dispose();
  }

  Future<void> _refrescar() async {
    ref.invalidate(auditoriaProvider(_consulta));
    await ref.read(auditoriaProvider(_consulta).future);
  }

  void _limpiar() {
    setState(() {
      _usuarioCtrl.clear();
      _accionCtrl.clear();
      _usuario = '';
      _accion = '';
      _modulo = null;
      _desde = null;
      _hasta = null;
      _pagina = 1;
    });
  }

  Future<void> _elegirFecha({required bool desde}) async {
    final hoy = DateTime.now();
    final inicial = desde ? _desde ?? _hasta ?? hoy : _hasta ?? _desde ?? hoy;
    final seleccionada = await showDatePicker(
      context: context,
      initialDate: inicial.isAfter(hoy) ? hoy : inicial,
      firstDate: desde ? DateTime(2020) : _desde ?? DateTime(2020),
      lastDate: hastaHoy(),
    );
    if (seleccionada == null || !mounted) return;
    setState(() {
      if (desde) {
        _desde = seleccionada;
      } else {
        _hasta = seleccionada;
      }
      _pagina = 1;
    });
  }

  DateTime hastaHoy() {
    final hoy = DateTime.now();
    return DateTime(hoy.year, hoy.month, hoy.day);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(auditoriaProvider(_consulta));
    final datos = async.valueOrNull;
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.history_rounded, size: 19), text: 'Eventos'),
              Tab(
                icon: Icon(Icons.people_alt_rounded, size: 19),
                text: 'Usuarios y actividad',
              ),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _eventosTab(context, async, datos),
                const UsuariosAuditoriaScreen(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _eventosTab(
    BuildContext context,
    AsyncValue<AuditoriaDatos> async,
    AuditoriaDatos? datos,
  ) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text(
                    'Auditoría administrativa',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  TextButton.icon(
                    onPressed: _limpiar,
                    icon: const Icon(Icons.filter_alt_off_rounded, size: 18),
                    label: const Text('Limpiar filtros'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  SizedBox(
                    width: 230,
                    child: TextField(
                      controller: _usuarioCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Usuario o responsable',
                        prefixIcon: Icon(Icons.person_search_rounded),
                        isDense: true,
                      ),
                      onChanged: (valor) => setState(() {
                        _usuario = valor.trim();
                        _pagina = 1;
                      }),
                    ),
                  ),
                  SizedBox(
                    width: 190,
                    child: TextField(
                      controller: _accionCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Acción o resultado',
                        prefixIcon: Icon(Icons.bolt_rounded),
                        isDense: true,
                      ),
                      onChanged: (valor) => setState(() {
                        _accion = valor.trim();
                        _pagina = 1;
                      }),
                    ),
                  ),
                  SizedBox(
                    width: 190,
                    child: DropdownButtonFormField<String>(
                      key: ValueKey(_modulo),
                      initialValue: _modulo,
                      decoration: const InputDecoration(
                        labelText: 'Módulo',
                        isDense: true,
                      ),
                      items: const [
                        DropdownMenuItem(value: null, child: Text('Todos')),
                        DropdownMenuItem(
                          value: 'equipo',
                          child: Text('Equipos'),
                        ),
                        DropdownMenuItem(
                          value: 'asignacion',
                          child: Text('Asignaciones'),
                        ),
                        DropdownMenuItem(
                          value: 'devolucion',
                          child: Text('Devoluciones'),
                        ),
                        DropdownMenuItem(
                          value: 'mantenimiento',
                          child: Text('Mantenimientos'),
                        ),
                        DropdownMenuItem(
                          value: 'solicitud',
                          child: Text('Solicitudes'),
                        ),
                        DropdownMenuItem(
                          value: 'usuario',
                          child: Text('Usuarios'),
                        ),
                      ],
                      onChanged: (valor) => setState(() {
                        _modulo = valor;
                        _pagina = 1;
                      }),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _elegirFecha(desde: true),
                    icon: const Icon(Icons.calendar_month_rounded, size: 18),
                    label: Text(
                      _desde == null
                          ? 'Desde'
                          : 'Desde ${fechaApi(_desde!.toIso8601String())}',
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _elegirFecha(desde: false),
                    icon: const Icon(Icons.calendar_month_rounded, size: 18),
                    label: Text(
                      _hasta == null
                          ? 'Hasta'
                          : 'Hasta ${fechaApi(_hasta!.toIso8601String())}',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: AutoRefresh(
            key: _autoRefreshKey,
            onRefresh: _refrescar,
            child: datos != null
                ? _listado(datos)
                : async.when(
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

  Widget _listado(AuditoriaDatos datos) {
    return RefreshIndicator(
      color: ctTurquesa,
      onRefresh: () =>
          _autoRefreshKey.currentState?.refreshNow() ?? _refrescar(),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        itemCount: datos.eventos.resultados.length + 2,
        itemBuilder: (context, index) {
          if (index == 0) return _resumen(datos.resumen);
          if (index == datos.eventos.resultados.length + 1) {
            return BarraPaginacion(
              paginaActual: _pagina,
              total: datos.eventos.count,
              tamanoPagina: _consulta.tamanoPagina,
              tieneAnterior: datos.eventos.tieneAnterior,
              tieneSiguiente: datos.eventos.tieneSiguiente,
              onCambiarPagina: (pagina) {
                setState(() => _pagina = pagina);
                _autoRefreshKey.currentState?.refreshNow();
              },
            );
          }
          return _tarjeta(datos.eventos.resultados[index - 1]);
        },
      ),
    );
  }

  Widget _resumen(AuditoriaResumen resumen) {
    return GridView.count(
      crossAxisCount: MediaQuery.of(context).size.width >= 900 ? 5 : 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: MediaQuery.of(context).size.width >= 900 ? 2.1 : 1.8,
      children: [
        KpiCard(
          icono: Icons.history_rounded,
          valor: resumen.totalEventos,
          etiqueta: 'Eventos filtrados',
          color: ctTurquesa,
        ),
        KpiCard(
          icono: Icons.archive_outlined,
          valor: resumen.equiposDadosDeBaja,
          etiqueta: 'Equipos de baja',
          color: ctTextoMudo,
        ),
        KpiCard(
          icono: Icons.schedule_rounded,
          valor: resumen.asignacionesVencidas,
          etiqueta: 'Asignaciones vencidas',
          color: ctAviso,
        ),
        KpiCard(
          icono: Icons.support_agent_rounded,
          valor: resumen.solicitudesPendientes,
          etiqueta: 'Solicitudes pendientes',
          color: ctInfo,
        ),
        KpiCard(
          icono: Icons.person_off_rounded,
          valor: resumen.usuariosInactivos,
          etiqueta: 'Usuarios inactivos',
          color: ctPeligro,
        ),
      ],
    );
  }

  Widget _tarjeta(EventoAuditoria evento) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Pill(
                  texto: evento.moduloLabel,
                  color: _colorModulo(evento.modulo),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    evento.fecha,
                    style: const TextStyle(color: ctTextoMudo, fontSize: 11),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              evento.referencia,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              evento.detalle,
              style: const TextStyle(color: ctTextoSuave, fontSize: 12.5),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: [
                Text(
                  'Responsable: ${evento.responsable}',
                  style: const TextStyle(fontSize: 11.5),
                ),
                Text(
                  'Acción: ${evento.accion}',
                  style: const TextStyle(fontSize: 11.5),
                ),
                Text(
                  'Resultado: ${evento.resultado}',
                  style: const TextStyle(fontSize: 11.5),
                ),
                if (evento.facultad.isNotEmpty)
                  Text(
                    'Facultad: ${evento.facultad}',
                    style: const TextStyle(fontSize: 11.5),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Color _colorModulo(String modulo) => switch (modulo) {
    'equipo' => ctTurquesa,
    'asignacion' || 'devolucion' => ctExito,
    'mantenimiento' => ctAviso,
    'solicitud' => ctPeligro,
    _ => ctInfo,
  };
}
