import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/network/api_response.dart';
import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/features/catalogos/data/catalogos_repository.dart';
import 'package:ticontrol_flutter/features/auth/data/auth_repository.dart';
import 'package:ticontrol_flutter/features/usuarios/data/usuarios_repository.dart';
import 'package:ticontrol_flutter/features/usuarios/presentation/usuario_form_screen.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';
import 'package:ticontrol_flutter/shared/widgets/widgets.dart';

/// Gestión de usuarios (solo admin): cuentas, roles, estado y facultades.
class UsuariosScreen extends ConsumerStatefulWidget {
  const UsuariosScreen({super.key});

  @override
  ConsumerState<UsuariosScreen> createState() => _UsuariosScreenState();
}

class _UsuariosScreenState extends ConsumerState<UsuariosScreen> {
  final _autoRefreshKey = GlobalKey<AutoRefreshState>();
  final _busquedaCtrl = TextEditingController();
  int _pagina = 1;
  String _busqueda = '';
  RolUsuario? _rol;
  int? _facultadId;
  bool _formularioAbierto = false;

  UsuariosConsulta get _consulta => UsuariosConsulta(
    busqueda: _busqueda,
    pagina: _pagina,
    rol: _rol?.codigo,
    facultadId: _facultadId,
  );

  @override
  void dispose() {
    _busquedaCtrl.dispose();
    super.dispose();
  }

  Future<void> _crearUsuario() async {
    setState(() => _formularioAbierto = true);
    final guardado = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => const UsuarioFormScreen()));
    if (!mounted) return;
    setState(() => _formularioAbierto = false);
    if (guardado != true) return;
    _pagina = 1;
    await _refrescar();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Usuario creado correctamente.')),
    );
  }

  Future<void> _refrescar() async {
    ref.invalidate(solicitantesProvider);
    ref.invalidate(solicitantesActivosProvider);
    ref.invalidate(usuariosProvider(_consulta));
    await ref.read(usuariosProvider(_consulta).future);
  }

  void _cambiarPagina(int pagina) {
    setState(() => _pagina = pagina);
    _autoRefreshKey.currentState?.refreshNow();
  }

  @override
  Widget build(BuildContext context) {
    final usuariosAsync = ref.watch(usuariosProvider(_consulta));
    final pagina = usuariosAsync.valueOrNull;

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
                    'Cuentas del sistema',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    '${pagina?.count ?? 0} usuarios',
                    style: const TextStyle(color: ctTextoMudo, fontSize: 12),
                  ),
                  OutlinedButton.icon(
                    onPressed: _crearUsuario,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Nuevo usuario'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  SizedBox(
                    width: 260,
                    child: TextField(
                      controller: _busquedaCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Buscar usuario',
                        prefixIcon: Icon(Icons.search_rounded),
                        isDense: true,
                      ),
                      onChanged: (valor) => setState(() {
                        _busqueda = valor.trim();
                        _pagina = 1;
                      }),
                    ),
                  ),
                  SizedBox(
                    width: 175,
                    child: DropdownButtonFormField<RolUsuario>(
                      key: ValueKey(_rol),
                      initialValue: _rol,
                      decoration: const InputDecoration(
                        labelText: 'Rol',
                        isDense: true,
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text('Todos los roles'),
                        ),
                        for (final rol in RolUsuario.values)
                          DropdownMenuItem(
                            value: rol,
                            child: Text(rol.etiqueta),
                          ),
                      ],
                      onChanged: (rol) => setState(() {
                        _rol = rol;
                        _pagina = 1;
                      }),
                    ),
                  ),
                  SizedBox(
                    width: 230,
                    child: ref
                        .watch(facultadesActivasProvider)
                        .when(
                          loading: () => const SizedBox.shrink(),
                          error: (_, _) => const SizedBox.shrink(),
                          data: (facultades) => DropdownButtonFormField<int>(
                            key: ValueKey(_facultadId),
                            initialValue: _facultadId,
                            decoration: const InputDecoration(
                              labelText: 'Facultad',
                              isDense: true,
                            ),
                            items: [
                              const DropdownMenuItem(
                                value: null,
                                child: Text('Todas las facultades'),
                              ),
                              for (final facultad in facultades)
                                DropdownMenuItem(
                                  value: facultad.id,
                                  child: Text(
                                    facultad.nombre,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (id) => setState(() {
                              _facultadId = id;
                              _pagina = 1;
                            }),
                          ),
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
            enabled: !_formularioAbierto,
            onRefresh: _refrescar,
            child: pagina != null
                ? _listado(pagina)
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

  Widget _listado(Pagina<UsuarioApp> pagina) {
    final usuarios = pagina.results;
    return RefreshIndicator(
      color: ctTurquesa,
      onRefresh: () =>
          _autoRefreshKey.currentState?.refreshNow() ?? _refrescar(),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
        itemCount: usuarios.length + 1,
        itemBuilder: (context, i) {
          if (usuarios.isEmpty) {
            return const Padding(
              padding: EdgeInsets.only(top: 80),
              child: VacioVista(
                mensaje: 'No hay usuarios registrados',
                icono: Icons.group_outlined,
              ),
            );
          }
          if (i == usuarios.length) {
            return BarraPaginacion(
              paginaActual: _pagina,
              total: pagina.count,
              tamanoPagina: _consulta.tamanoPagina,
              tieneAnterior: pagina.tieneAnterior,
              tieneSiguiente: pagina.tieneSiguiente,
              onCambiarPagina: _cambiarPagina,
            );
          }
          return _tarjeta(usuarios[i]);
        },
      ),
    );
  }

  Widget _tarjeta(UsuarioApp usuario) {
    final facultad = usuario.facultadNombre.isNotEmpty
        ? usuario.facultadNombre
        : (usuario.facultades.isNotEmpty
              ? usuario.facultades.map((f) => f.nombre).join(', ')
              : 'Sin facultad');

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () =>
            context.push('/usuario/${Uri.encodeComponent(usuario.username)}'),
        child: ListTile(
          leading: Avatar(iniciales: usuario.iniciales),
          title: Text(
            usuario.nombre,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            '@${usuario.username} · $facultad',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: ctTextoMudo, fontSize: 11.5),
          ),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Pill(
                texto: usuario.rol.etiqueta,
                color: usuario.rol == RolUsuario.admin ? ctTurquesa : ctInfo,
              ),
              const SizedBox(height: 4),
              Pill(
                texto: usuario.activo ? 'Activa' : 'Inactiva',
                color: usuario.activo ? ctExito : const Color(0xFF94A3B8),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
