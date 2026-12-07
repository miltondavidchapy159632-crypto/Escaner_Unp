import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/features/auditoria/data/auditoria_repository.dart';
import 'package:ticontrol_flutter/features/auditoria/domain/usuario_auditoria.dart';
import 'package:ticontrol_flutter/features/auth/data/auth_repository.dart';
import 'package:ticontrol_flutter/shared/widgets/widgets.dart';

/// Pestaña administrativa con el resumen de usuarios y su actividad.
class UsuariosAuditoriaScreen extends ConsumerStatefulWidget {
  const UsuariosAuditoriaScreen({super.key});

  @override
  ConsumerState<UsuariosAuditoriaScreen> createState() =>
      _UsuariosAuditoriaScreenState();
}

class _UsuariosAuditoriaScreenState
    extends ConsumerState<UsuariosAuditoriaScreen> {
  static const int _tamanoPagina = 20;

  final _autoRefreshKey = GlobalKey<AutoRefreshState>();
  final _buscarCtrl = TextEditingController();
  int _pagina = 1;
  String _busqueda = '';
  String? _rol;
  String? _activo;
  DateTime? _desde;
  DateTime? _hasta;

  UsuariosAuditoriaConsulta get _consulta => UsuariosAuditoriaConsulta(
    pagina: _pagina,
    tamanoPagina: _tamanoPagina,
    search: _busqueda,
    rol: _rol,
    activo: _activo,
    desde: _fechaApi(_desde),
    hasta: _fechaApi(_hasta),
  );

  @override
  void dispose() {
    _buscarCtrl.dispose();
    super.dispose();
  }

  Future<void> _refrescar() async {
    ref.invalidate(usuariosAuditoriaProvider(_consulta));
    await ref.read(usuariosAuditoriaProvider(_consulta).future);
  }

  void _cambiarPagina(int pagina) {
    setState(() => _pagina = pagina);
    _autoRefreshKey.currentState?.refreshNow();
  }

  Future<void> _elegirFecha({required bool desde}) async {
    final ahora = DateTime.now();
    final inicial = (desde ? _desde : _hasta) ?? ahora;
    final fecha = await showDatePicker(
      context: context,
      initialDate: inicial.isAfter(ahora) ? ahora : inicial,
      firstDate: DateTime(2020),
      lastDate: ahora,
      helpText: desde ? 'Desde' : 'Hasta',
    );
    if (fecha == null || !mounted) return;
    setState(() {
      if (desde) {
        _desde = fecha;
      } else {
        _hasta = fecha;
      }
      _pagina = 1;
    });
  }

  void _limpiarFiltros() {
    _buscarCtrl.clear();
    setState(() {
      _busqueda = '';
      _rol = null;
      _activo = null;
      _desde = null;
      _hasta = null;
      _pagina = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final usuariosAsync = ref.watch(usuariosAuditoriaProvider(_consulta));
    final datos = usuariosAsync.valueOrNull;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text(
                    'Usuarios y actividad',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    '${datos?.pagina.count ?? 0} usuarios',
                    style: const TextStyle(color: ctTextoMudo, fontSize: 12),
                  ),
                  OutlinedButton.icon(
                    onPressed: _refrescar,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Actualizar'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, constraints) {
                  final compacto = constraints.maxWidth < 520;
                  final buscar = TextField(
                    controller: _buscarCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Buscar usuario',
                      hintText: 'Usuario, nombre o correo',
                      prefixIcon: Icon(Icons.search_rounded),
                      isDense: true,
                    ),
                    onChanged: (valor) => setState(() {
                      _busqueda = valor.trim();
                      _pagina = 1;
                    }),
                  );
                  final filtroRol = DropdownButtonFormField<String>(
                    key: ValueKey(_rol),
                    initialValue: _rol,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Rol',
                      isDense: true,
                    ),
                    items: const [
                      DropdownMenuItem(value: null, child: Text('Todos')),
                      DropdownMenuItem(
                        value: 'ADMIN',
                        child: Text('Administrador'),
                      ),
                      DropdownMenuItem(
                        value: 'TECNICO',
                        child: Text('Técnico'),
                      ),
                      DropdownMenuItem(
                        value: 'SOLICITANTE',
                        child: Text('Solicitante'),
                      ),
                    ],
                    onChanged: (valor) => setState(() {
                      _rol = valor;
                      _pagina = 1;
                    }),
                  );
                  final filtroEstado = DropdownButtonFormField<String>(
                    key: ValueKey(_activo),
                    initialValue: _activo,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Estado',
                      isDense: true,
                    ),
                    items: const [
                      DropdownMenuItem(value: null, child: Text('Todos')),
                      DropdownMenuItem(value: 'true', child: Text('Activos')),
                      DropdownMenuItem(
                        value: 'false',
                        child: Text('Inactivos'),
                      ),
                    ],
                    onChanged: (valor) => setState(() {
                      _activo = valor;
                      _pagina = 1;
                    }),
                  );
                  final desde = _botonFecha(
                    etiqueta: 'Desde',
                    fecha: _desde,
                    onPressed: () => _elegirFecha(desde: true),
                  );
                  final hasta = _botonFecha(
                    etiqueta: 'Hasta',
                    fecha: _hasta,
                    onPressed: () => _elegirFecha(desde: false),
                  );
                  final limpiar = TextButton.icon(
                    onPressed: _limpiarFiltros,
                    icon: const Icon(Icons.filter_alt_off_rounded, size: 18),
                    label: const Text('Limpiar'),
                  );
                  if (compacto) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        buscar,
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(child: filtroRol),
                            const SizedBox(width: 10),
                            Expanded(child: filtroEstado),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(child: desde),
                            const SizedBox(width: 10),
                            Expanded(child: hasta),
                          ],
                        ),
                        Align(alignment: Alignment.centerRight, child: limpiar),
                      ],
                    );
                  }
                  return Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.end,
                    children: [
                      SizedBox(width: 250, child: buscar),
                      SizedBox(width: 170, child: filtroRol),
                      SizedBox(width: 150, child: filtroEstado),
                      SizedBox(width: 150, child: desde),
                      SizedBox(width: 150, child: hasta),
                      limpiar,
                    ],
                  );
                },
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
                : usuariosAsync.when(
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

  Widget _botonFecha({
    required String etiqueta,
    required DateTime? fecha,
    required VoidCallback onPressed,
  }) {
    final texto = fecha == null ? etiqueta : _fechaVisible(fecha);
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.calendar_month_rounded, size: 17),
      label: Text(
        texto,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12),
      ),
      style: OutlinedButton.styleFrom(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      ),
    );
  }

  Widget _listado(UsuariosAuditoriaDatos datos) {
    final usuarios = datos.pagina.results;
    return RefreshIndicator(
      color: ctTurquesa,
      onRefresh: () =>
          _autoRefreshKey.currentState?.refreshNow() ?? _refrescar(),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
        itemCount: usuarios.isEmpty ? 2 : usuarios.length + 2,
        itemBuilder: (context, indice) {
          if (indice == 0) return _resumen(datos.resumen);
          if (usuarios.isEmpty) {
            return const Padding(
              padding: EdgeInsets.only(top: 70),
              child: VacioVista(
                mensaje: 'No se encontraron usuarios para los filtros.',
                icono: Icons.group_off_outlined,
              ),
            );
          }
          if (indice <= usuarios.length) {
            return _tarjeta(usuarios[indice - 1]);
          }
          return BarraPaginacion(
            paginaActual: _pagina,
            total: datos.pagina.count,
            tamanoPagina: _tamanoPagina,
            tieneAnterior: datos.pagina.tieneAnterior,
            tieneSiguiente: datos.pagina.tieneSiguiente,
            onCambiarPagina: _cambiarPagina,
          );
        },
      ),
    );
  }

  Widget _resumen(ResumenUsuariosAuditoria resumen) {
    return LayoutBuilder(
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
                icono: Icons.people_alt_rounded,
                valor: resumen.totalUsuarios,
                etiqueta: 'Usuarios listados',
                color: ctTurquesa,
              ),
            ),
            SizedBox(
              width: ancho,
              child: KpiCard(
                icono: Icons.verified_user_rounded,
                valor: resumen.conSesionActiva,
                etiqueta: 'Con sesión activa',
                color: ctExito,
              ),
            ),
            SizedBox(
              width: ancho,
              child: KpiCard(
                icono: Icons.bolt_rounded,
                valor: resumen.accionesPeriodo,
                etiqueta: 'Acciones registradas',
                color: ctInfo,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _tarjeta(UsuarioAuditoria usuario) {
    final nombre = usuario.nombre.isNotEmpty
        ? usuario.nombre
        : usuario.username;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => context.push(
          '/panel/auditoria/usuarios/${Uri.encodeComponent(usuario.username)}',
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final compacto = constraints.maxWidth < 520;
                  final identidad = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '@${usuario.username}',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        nombre,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: ctTextoSuave,
                          fontSize: 12,
                        ),
                      ),
                      Text(
                        usuario.email.isEmpty ? 'Sin correo' : usuario.email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: ctTextoMudo,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  );
                  final insignias = Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    alignment: WrapAlignment.end,
                    children: [
                      Pill(
                        texto: usuario.rolLabel.isEmpty
                            ? usuario.rol
                            : usuario.rolLabel,
                        color: _colorRol(usuario.rol),
                      ),
                      Pill(
                        texto: usuario.activo ? 'Activo' : 'Inactivo',
                        color: usuario.activo
                            ? ctExito
                            : const Color(0xFF94A3B8),
                      ),
                    ],
                  );
                  final avatar = Avatar(iniciales: _iniciales(nombre));
                  if (compacto) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            avatar,
                            const SizedBox(width: 11),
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
                      const SizedBox(width: 11),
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
                    'Último acceso',
                    fechaHoraAuditoria(usuario.ultimoAcceso),
                  ),
                  _dato(
                    'Última actividad',
                    fechaHoraAuditoria(usuario.ultimaActividad),
                  ),
                  _dato(
                    'IP',
                    usuario.ultimaIp.isEmpty ? '—' : usuario.ultimaIp,
                  ),
                  _dato(
                    'Dispositivo',
                    usuario.ultimoDispositivo.isEmpty
                        ? 'Desconocido'
                        : usuario.ultimoDispositivo,
                  ),
                  _dato(
                    'Facultad',
                    usuario.facultad.isEmpty ? '—' : usuario.facultad,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Pill(
                    texto: '${usuario.sesionesActivas} sesiones activas',
                    color: usuario.sesionesActivas > 0 ? ctExito : ctTextoMudo,
                  ),
                  Pill(texto: '${usuario.acciones} acciones', color: ctInfo),
                  if (usuario.ultimaAccion.isNotEmpty)
                    Text(
                      'Última: ${usuario.ultimaAccion}',
                      style: const TextStyle(
                        color: ctTextoMudo,
                        fontSize: 11.5,
                      ),
                    ),
                  TextButton.icon(
                    onPressed: () => context.push(
                      '/panel/auditoria/usuarios/${Uri.encodeComponent(usuario.username)}',
                    ),
                    icon: const Icon(Icons.visibility_rounded, size: 17),
                    label: const Text('Ver detalle'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dato(String etiqueta, String valor) {
    return SizedBox(
      width: 195,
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

  String _fechaVisible(DateTime fecha) {
    final dia = fecha.day.toString().padLeft(2, '0');
    final mes = fecha.month.toString().padLeft(2, '0');
    return '$dia/$mes/${fecha.year}';
  }

  String? _fechaApi(DateTime? fecha) {
    if (fecha == null) return null;
    final mes = fecha.month.toString().padLeft(2, '0');
    final dia = fecha.day.toString().padLeft(2, '0');
    return '${fecha.year}-$mes-$dia';
  }
}
