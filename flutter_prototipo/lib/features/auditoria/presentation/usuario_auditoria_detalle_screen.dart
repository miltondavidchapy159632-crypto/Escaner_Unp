import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/network/api_response.dart';
import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/features/auditoria/data/auditoria_repository.dart';
import 'package:ticontrol_flutter/features/auditoria/domain/evento_auditoria.dart';
import 'package:ticontrol_flutter/features/auditoria/domain/usuario_auditoria.dart';
import 'package:ticontrol_flutter/features/auth/data/auth_repository.dart';
import 'package:ticontrol_flutter/shared/widgets/widgets.dart';

/// Detalle administrativo de un usuario: sesiones y actividad.
class UsuarioAuditoriaDetalleScreen extends ConsumerWidget {
  const UsuarioAuditoriaDetalleScreen({super.key, required this.username});

  final String username;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detalleAsync = ref.watch(usuarioAuditoriaDetalleProvider(username));
    return Scaffold(
      appBar: AppBar(
        title: Text('Actividad de @$username'),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: () {
              ref.invalidate(usuarioAuditoriaDetalleProvider(username));
              ref.invalidate(sesionesAuditoriaProvider);
              ref.invalidate(actividadAuditoriaProvider);
            },
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: detalleAsync.when(
        loading: () => const CargandoVista(),
        error: (error, _) => ErrorVista(
          mensaje: mensajeDeError(error),
          onReintentar: () =>
              ref.invalidate(usuarioAuditoriaDetalleProvider(username)),
        ),
        data: (detalle) => _contenido(context, detalle),
      ),
    );
  }

  Widget _contenido(BuildContext context, UsuarioAuditoriaDetalle detalle) {
    final usuario = detalle.usuario;
    return DefaultTabController(
      length: 2,
      child: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          SliverToBoxAdapter(child: _cabecera(usuario, detalle.resumen)),
          const SliverPersistentHeader(
            pinned: true,
            delegate: _TabBarHeaderDelegate(
              tabBar: TabBar(
                tabs: [
                  Tab(
                    icon: Icon(Icons.devices_rounded, size: 19),
                    text: 'Sesiones',
                  ),
                  Tab(
                    icon: Icon(Icons.timeline_rounded, size: 19),
                    text: 'Actividad',
                  ),
                ],
              ),
            ),
          ),
        ],
        body: TabBarView(
          children: [
            SesionesUsuarioTab(username: usuario.username),
            ActividadUsuarioTab(username: usuario.username),
          ],
        ),
      ),
    );
  }

  Widget _cabecera(UsuarioAuditoria usuario, ResumenUsuarioAuditoria resumen) {
    final nombre = usuario.nombre.isNotEmpty
        ? usuario.nombre
        : usuario.username;
    final identidad = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '@${usuario.username}',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
        Text(nombre, style: const TextStyle(color: ctTextoSuave, fontSize: 13)),
        Text(
          usuario.email.isEmpty ? 'Sin correo' : usuario.email,
          style: const TextStyle(color: ctTextoMudo, fontSize: 11.5),
        ),
      ],
    );
    final insignias = Wrap(
      spacing: 6,
      runSpacing: 6,
      alignment: WrapAlignment.end,
      children: [
        Pill(
          texto: usuario.rolLabel.isEmpty ? usuario.rol : usuario.rolLabel,
          color: _colorRol(usuario.rol),
        ),
        Pill(
          texto: usuario.activo ? 'Activo' : 'Inactivo',
          color: usuario.activo ? ctExito : const Color(0xFF94A3B8),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final compacto = constraints.maxWidth < 520;
              final avatar = Avatar(iniciales: _iniciales(nombre));
              if (compacto) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        avatar,
                        const SizedBox(width: 12),
                        Expanded(child: identidad),
                      ],
                    ),
                    const SizedBox(height: 8),
                    insignias,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  avatar,
                  const SizedBox(width: 12),
                  Expanded(child: identidad),
                  const SizedBox(width: 8),
                  insignias,
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 14,
            runSpacing: 8,
            children: [
              _dato(
                'Facultad',
                usuario.facultad.isEmpty ? 'Sin facultad' : usuario.facultad,
              ),
              _dato('Registro', fechaHoraAuditoria(usuario.fechaRegistro)),
              _dato('Último acceso', fechaHoraAuditoria(usuario.ultimoAcceso)),
              _dato(
                'Última actividad',
                fechaHoraAuditoria(resumen.ultimaActividad),
              ),
              _dato(
                'Última IP',
                resumen.ultimaIp.isEmpty ? '—' : resumen.ultimaIp,
              ),
              _dato(
                'Dispositivo',
                resumen.ultimoDispositivo.isEmpty
                    ? 'Desconocido'
                    : resumen.ultimoDispositivo,
              ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final ancho = constraints.maxWidth >= 700
                  ? (constraints.maxWidth - 20) / 3
                  : constraints.maxWidth;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  SizedBox(
                    width: ancho,
                    child: KpiCard(
                      icono: Icons.devices_rounded,
                      valor: resumen.sesiones,
                      etiqueta: 'Sesiones registradas',
                      color: ctInfo,
                    ),
                  ),
                  SizedBox(
                    width: ancho,
                    child: KpiCard(
                      icono: Icons.verified_user_rounded,
                      valor: resumen.sesionesActivas,
                      etiqueta: 'Sesiones activas',
                      color: ctExito,
                    ),
                  ),
                  SizedBox(
                    width: ancho,
                    child: KpiCard(
                      icono: Icons.bolt_rounded,
                      valor: resumen.acciones,
                      etiqueta: 'Acciones registradas',
                      color: ctTurquesa,
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _dato(String etiqueta, String valor) {
    return SizedBox(
      width: 190,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            etiqueta,
            style: const TextStyle(color: ctTextoMudo, fontSize: 10.5),
          ),
          Text(
            valor,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: ctTextoSuave, fontSize: 11.5),
          ),
        ],
      ),
    );
  }

  Color _colorRol(String rol) {
    return switch (rol) {
      'ADMIN' => ctTurquesa,
      'TECNICO' => ctInfo,
      'SOLICITANTE' => ctExito,
      _ => ctTextoMudo,
    };
  }

  String _iniciales(String nombre) {
    final partes = nombre
        .trim()
        .split(RegExp(r'\s+'))
        .where((parte) => parte.isNotEmpty)
        .toList();
    if (partes.isEmpty) return '?';
    if (partes.length == 1) return partes.first.substring(0, 1).toUpperCase();
    return '${partes.first[0]}${partes.last[0]}'.toUpperCase();
  }
}

class SesionesUsuarioTab extends ConsumerStatefulWidget {
  const SesionesUsuarioTab({super.key, required this.username});

  final String username;

  @override
  ConsumerState<SesionesUsuarioTab> createState() => _SesionesUsuarioTabState();
}

class _SesionesUsuarioTabState extends ConsumerState<SesionesUsuarioTab> {
  static const int _tamanoPagina = 20;
  final _autoRefreshKey = GlobalKey<AutoRefreshState>();
  int _pagina = 1;
  String? _estado;

  SesionesAuditoriaConsulta get _consulta => SesionesAuditoriaConsulta(
    username: widget.username,
    pagina: _pagina,
    tamanoPagina: _tamanoPagina,
    estado: _estado,
  );

  Future<void> _refrescar() async {
    ref.invalidate(sesionesAuditoriaProvider(_consulta));
    await ref.read(sesionesAuditoriaProvider(_consulta).future);
  }

  void _cambiarPagina(int pagina) {
    setState(() => _pagina = pagina);
    _autoRefreshKey.currentState?.refreshNow();
  }

  @override
  Widget build(BuildContext context) {
    final sesionesAsync = ref.watch(sesionesAuditoriaProvider(_consulta));
    final pagina = sesionesAsync.valueOrNull;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compacto = constraints.maxWidth < 520;
              final filtro = SizedBox(
                width: compacto ? constraints.maxWidth : 175,
                child: DropdownButtonFormField<String>(
                  key: ValueKey(_estado),
                  initialValue: _estado,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Estado',
                    isDense: true,
                  ),
                  items: const [
                    DropdownMenuItem(value: null, child: Text('Todas')),
                    DropdownMenuItem(value: 'ACTIVA', child: Text('Activas')),
                    DropdownMenuItem(value: 'CERRADA', child: Text('Cerradas')),
                    DropdownMenuItem(
                      value: 'EXPIRADA',
                      child: Text('Expiradas'),
                    ),
                  ],
                  onChanged: (valor) => setState(() {
                    _estado = valor;
                    _pagina = 1;
                  }),
                ),
              );
              final boton = OutlinedButton.icon(
                onPressed: _refrescar,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Actualizar'),
              );
              if (compacto) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [filtro, const SizedBox(height: 10), boton],
                );
              }
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.end,
                children: [filtro, boton],
              );
            },
          ),
        ),
        Expanded(
          child: AutoRefresh(
            key: _autoRefreshKey,
            onRefresh: _refrescar,
            child: pagina != null
                ? _listado(pagina)
                : sesionesAsync.when(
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

  Widget _listado(Pagina<SesionAuditoria> pagina) {
    final sesiones = pagina.results;
    return RefreshIndicator(
      color: ctTurquesa,
      onRefresh: () =>
          _autoRefreshKey.currentState?.refreshNow() ?? _refrescar(),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
        itemCount: sesiones.isEmpty ? 1 : sesiones.length + 1,
        itemBuilder: (context, indice) {
          if (sesiones.isEmpty) {
            return const Padding(
              padding: EdgeInsets.only(top: 70),
              child: VacioVista(
                mensaje: 'Sin sesiones registradas.',
                icono: Icons.devices_other_rounded,
              ),
            );
          }
          if (indice == sesiones.length) {
            return BarraPaginacion(
              paginaActual: _pagina,
              total: pagina.count,
              tamanoPagina: _tamanoPagina,
              tieneAnterior: pagina.tieneAnterior,
              tieneSiguiente: pagina.tieneSiguiente,
              onCambiarPagina: _cambiarPagina,
            );
          }
          return _tarjeta(sesiones[indice]);
        },
      ),
    );
  }

  Widget _tarjeta(SesionAuditoria sesion) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Pill(
                  texto: sesion.origenLabel.isEmpty
                      ? sesion.origen
                      : sesion.origenLabel,
                  color: _colorOrigen(sesion.origen),
                ),
                Pill(
                  texto: sesion.estado.isEmpty ? '—' : sesion.estado,
                  color: _colorEstado(sesion.estado),
                ),
                Text(
                  fechaHoraAuditoria(sesion.iniciadaEn),
                  style: const TextStyle(color: ctTextoMudo, fontSize: 11.5),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 14,
              runSpacing: 8,
              children: [
                _dato('Inicio', fechaHoraAuditoria(sesion.iniciadaEn)),
                _dato('Cierre', fechaHoraAuditoria(sesion.cerradaEn)),
                _dato('Duración', duracionAuditoria(sesion.duracionSegundos)),
                _dato('IP', sesion.ip.isEmpty ? '—' : sesion.ip),
                _dato(
                  'Dispositivo',
                  sesion.dispositivo.isEmpty ? '—' : sesion.dispositivo,
                ),
                _dato(
                  'Navegador',
                  sesion.navegador.isEmpty ? '—' : sesion.navegador,
                ),
                _dato(
                  'Sistema operativo',
                  sesion.sistemaOperativo.isEmpty
                      ? '—'
                      : sesion.sistemaOperativo,
                ),
                _dato(
                  'App',
                  sesion.appVersion.isEmpty ? '—' : sesion.appVersion,
                ),
                _dato(
                  'Motivo de cierre',
                  sesion.motivoCierreLabel.isEmpty
                      ? '—'
                      : sesion.motivoCierreLabel,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _dato(String etiqueta, String valor) {
    return SizedBox(
      width: 180,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            etiqueta,
            style: const TextStyle(color: ctTextoMudo, fontSize: 10.5),
          ),
          Text(
            valor,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: ctTextoSuave, fontSize: 11.5),
          ),
        ],
      ),
    );
  }

  Color _colorOrigen(String origen) {
    return switch (origen) {
      'FLUTTER_ANDROID' || 'FLUTTER_WINDOWS' || 'FLUTTER_WEB' => ctTurquesa,
      'WEB' => ctInfo,
      _ => ctTextoMudo,
    };
  }

  Color _colorEstado(String estado) {
    return switch (estado) {
      'ACTIVA' => ctExito,
      'EXPIRADA' => ctAviso,
      _ => ctTextoMudo,
    };
  }
}

class ActividadUsuarioTab extends ConsumerStatefulWidget {
  const ActividadUsuarioTab({super.key, required this.username});

  final String username;

  @override
  ConsumerState<ActividadUsuarioTab> createState() =>
      _ActividadUsuarioTabState();
}

class _ActividadUsuarioTabState extends ConsumerState<ActividadUsuarioTab> {
  static const int _tamanoPagina = 20;
  final _autoRefreshKey = GlobalKey<AutoRefreshState>();
  int _pagina = 1;
  String? _modulo;
  String? _resultado;

  ActividadAuditoriaConsulta get _consulta => ActividadAuditoriaConsulta(
    username: widget.username,
    pagina: _pagina,
    tamanoPagina: _tamanoPagina,
    modulo: _modulo,
    resultado: _resultado,
  );

  Future<void> _refrescar() async {
    ref.invalidate(actividadAuditoriaProvider(_consulta));
    await ref.read(actividadAuditoriaProvider(_consulta).future);
  }

  void _cambiarPagina(int pagina) {
    setState(() => _pagina = pagina);
    _autoRefreshKey.currentState?.refreshNow();
  }

  @override
  Widget build(BuildContext context) {
    final actividadAsync = ref.watch(actividadAuditoriaProvider(_consulta));
    final pagina = actividadAsync.valueOrNull;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compacto = constraints.maxWidth < 520;
              final filtroModulo = SizedBox(
                width: compacto ? constraints.maxWidth : 190,
                child: DropdownButtonFormField<String>(
                  key: ValueKey(_modulo),
                  initialValue: _modulo,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Módulo',
                    isDense: true,
                  ),
                  items: const [
                    DropdownMenuItem(value: null, child: Text('Todos')),
                    DropdownMenuItem(
                      value: 'AUTH',
                      child: Text('Autenticación'),
                    ),
                    DropdownMenuItem(value: 'PERFIL', child: Text('Perfil')),
                    DropdownMenuItem(value: 'EQUIPO', child: Text('Equipo')),
                    DropdownMenuItem(
                      value: 'ASIGNACION',
                      child: Text('Asignación'),
                    ),
                    DropdownMenuItem(
                      value: 'DEVOLUCION',
                      child: Text('Devolución'),
                    ),
                    DropdownMenuItem(
                      value: 'MANTENIMIENTO',
                      child: Text('Mantenimiento'),
                    ),
                    DropdownMenuItem(
                      value: 'SOLICITUD',
                      child: Text('Solicitud'),
                    ),
                    DropdownMenuItem(value: 'USUARIO', child: Text('Usuario')),
                    DropdownMenuItem(
                      value: 'FACULTAD',
                      child: Text('Facultad'),
                    ),
                    DropdownMenuItem(
                      value: 'AUDITORIA',
                      child: Text('Auditoría'),
                    ),
                    DropdownMenuItem(value: 'SISTEMA', child: Text('Sistema')),
                  ],
                  onChanged: (valor) => setState(() {
                    _modulo = valor;
                    _pagina = 1;
                  }),
                ),
              );
              final filtroResultado = SizedBox(
                width: compacto ? constraints.maxWidth : 160,
                child: DropdownButtonFormField<String>(
                  key: ValueKey(_resultado),
                  initialValue: _resultado,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Resultado',
                    isDense: true,
                  ),
                  items: const [
                    DropdownMenuItem(value: null, child: Text('Todos')),
                    DropdownMenuItem(value: 'EXITO', child: Text('Éxito')),
                    DropdownMenuItem(value: 'FALLO', child: Text('Fallo')),
                    DropdownMenuItem(
                      value: 'BLOQUEADO',
                      child: Text('Bloqueado'),
                    ),
                  ],
                  onChanged: (valor) => setState(() {
                    _resultado = valor;
                    _pagina = 1;
                  }),
                ),
              );
              final boton = OutlinedButton.icon(
                onPressed: _refrescar,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Actualizar'),
              );
              if (compacto) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    filtroModulo,
                    const SizedBox(height: 10),
                    filtroResultado,
                    const SizedBox(height: 10),
                    boton,
                  ],
                );
              }
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.end,
                children: [filtroModulo, filtroResultado, boton],
              );
            },
          ),
        ),
        Expanded(
          child: AutoRefresh(
            key: _autoRefreshKey,
            onRefresh: _refrescar,
            child: pagina != null
                ? _listado(pagina)
                : actividadAsync.when(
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

  Widget _listado(Pagina<EventoAuditoria> pagina) {
    final eventos = pagina.results;
    return RefreshIndicator(
      color: ctTurquesa,
      onRefresh: () =>
          _autoRefreshKey.currentState?.refreshNow() ?? _refrescar(),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
        itemCount: eventos.isEmpty ? 1 : eventos.length + 1,
        itemBuilder: (context, indice) {
          if (eventos.isEmpty) {
            return const Padding(
              padding: EdgeInsets.only(top: 70),
              child: VacioVista(
                mensaje: 'Sin actividad registrada.',
                icono: Icons.timeline_rounded,
              ),
            );
          }
          if (indice == eventos.length) {
            return BarraPaginacion(
              paginaActual: _pagina,
              total: pagina.count,
              tamanoPagina: _tamanoPagina,
              tieneAnterior: pagina.tieneAnterior,
              tieneSiguiente: pagina.tieneSiguiente,
              onCambiarPagina: _cambiarPagina,
            );
          }
          return _tarjeta(eventos[indice]);
        },
      ),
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
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Pill(
                  texto: evento.moduloLabel.isEmpty
                      ? evento.modulo
                      : evento.moduloLabel,
                  color: _colorModulo(evento.modulo),
                ),
                Pill(
                  texto: evento.resultadoLabel.isEmpty
                      ? evento.resultado
                      : evento.resultadoLabel,
                  color: _colorResultado(evento.resultado),
                ),
                Text(
                  evento.fecha,
                  style: const TextStyle(color: ctTextoMudo, fontSize: 11.5),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              evento.accionLabel.isEmpty ? evento.accion : evento.accionLabel,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
            ),
            if (evento.detalle.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                evento.detalle,
                style: const TextStyle(color: ctTextoSuave, fontSize: 12),
              ),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 14,
              runSpacing: 8,
              children: [
                _dato(
                  'Referencia',
                  evento.referencia.isEmpty ? '—' : evento.referencia,
                ),
                _dato('IP', evento.ip.isEmpty ? '—' : evento.ip),
                _dato(
                  'Dispositivo',
                  evento.dispositivo.isEmpty ? '—' : evento.dispositivo,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _dato(String etiqueta, String valor) {
    return SizedBox(
      width: 180,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            etiqueta,
            style: const TextStyle(color: ctTextoMudo, fontSize: 10.5),
          ),
          Text(
            valor,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: ctTextoSuave, fontSize: 11.5),
          ),
        ],
      ),
    );
  }

  Color _colorModulo(String modulo) {
    return switch (modulo) {
      'AUTH' => ctInfo,
      'EQUIPO' => ctTurquesa,
      'ASIGNACION' || 'DEVOLUCION' => ctExito,
      'MANTENIMIENTO' => ctAviso,
      'SOLICITUD' => ctPeligro,
      _ => ctTextoMudo,
    };
  }

  Color _colorResultado(String resultado) {
    return switch (resultado) {
      'EXITO' => ctExito,
      'FALLO' => ctPeligro,
      'BLOQUEADO' => ctAviso,
      _ => ctTextoMudo,
    };
  }
}

class _TabBarHeaderDelegate extends SliverPersistentHeaderDelegate {
  const _TabBarHeaderDelegate({required this.tabBar});

  final TabBar tabBar;

  @override
  double get minExtent => tabBar.preferredSize.height;

  @override
  double get maxExtent => tabBar.preferredSize.height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: tabBar,
    );
  }

  @override
  bool shouldRebuild(covariant _TabBarHeaderDelegate oldDelegate) =>
      oldDelegate.tabBar != tabBar;
}
