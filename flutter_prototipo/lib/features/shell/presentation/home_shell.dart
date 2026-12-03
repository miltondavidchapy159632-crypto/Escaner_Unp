import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';
import 'package:ticontrol_flutter/shared/widgets/widgets.dart';

class _Seccion {
  const _Seccion({
    required this.ruta,
    required this.titulo,
    required this.etiqueta,
    required this.icono,
  });

  final String ruta;
  final String titulo;
  final String etiqueta;
  final IconData icono;
}

const _secciones = [
  _Seccion(
    ruta: '/panel/dashboard',
    titulo: 'Panel de control',
    etiqueta: 'Panel',
    icono: Icons.speed_rounded,
  ),
  _Seccion(
    ruta: '/panel/equipos',
    titulo: 'Inventario de equipos',
    etiqueta: 'Equipos',
    icono: Icons.devices_rounded,
  ),
  _Seccion(
    ruta: '/panel/asignaciones',
    titulo: 'Asignación de equipos',
    etiqueta: 'Asignaciones',
    icono: Icons.swap_horiz_rounded,
  ),
  _Seccion(
    ruta: '/panel/mantenimiento',
    titulo: 'Mantenimiento',
    etiqueta: 'Mantenimiento',
    icono: Icons.build_rounded,
  ),
  _Seccion(
    ruta: '/panel/solicitudes',
    titulo: 'Solicitudes de soporte',
    etiqueta: 'Solicitudes',
    icono: Icons.support_agent_rounded,
  ),
  _Seccion(
    ruta: '/panel/escaner',
    titulo: 'Escáner de equipos',
    etiqueta: 'Escáner',
    icono: Icons.qr_code_scanner_rounded,
  ),
  _Seccion(
    ruta: '/panel/usuarios',
    titulo: 'Gestión de usuarios',
    etiqueta: 'Usuarios',
    icono: Icons.group_rounded,
  ),
  _Seccion(
    ruta: '/panel/facultades',
    titulo: 'Gestión de facultades',
    etiqueta: 'Facultades',
    icono: Icons.account_balance_rounded,
  ),
  _Seccion(
    ruta: '/panel/mis-equipos',
    titulo: 'Mis equipos',
    etiqueta: 'Mis equipos',
    icono: Icons.inventory_2_outlined,
  ),
  _Seccion(
    ruta: '/panel/perfil',
    titulo: 'Mi perfil',
    etiqueta: 'Mi perfil',
    icono: Icons.person_outline_rounded,
  ),
  _Seccion(
    ruta: '/panel/estadisticas',
    titulo: 'Estadísticas por facultad',
    etiqueta: 'Estadísticas',
    icono: Icons.bar_chart_rounded,
  ),
  _Seccion(
    ruta: '/panel/auditoria',
    titulo: 'Auditoría administrativa',
    etiqueta: 'Auditoría',
    icono: Icons.history_rounded,
  ),
];

/// Caparazón del panel: sidebar (drawer) oscuro + barra superior delgada.
class HomeShell extends ConsumerWidget {
  const HomeShell({super.key, required this.child});

  final Widget child;

  List<int> _visiblesPara(RolUsuario rol) {
    if (rol == RolUsuario.admin) return [0, 1, 2, 3, 4, 5, 6, 7, 9, 10, 11];
    if (rol == RolUsuario.solicitante) return [0, 1, 4, 5, 8, 9];
    return [0, 1, 3, 4, 5, 9];
  }

  int _indiceActual(String ruta, List<int> visibles) {
    for (final indice in visibles) {
      final seccion = _secciones[indice];
      if (ruta == seccion.ruta || ruta.startsWith('${seccion.ruta}/')) {
        return indice;
      }
    }
    return visibles.first;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usuario = ref.watch(authControllerProvider).user;
    if (usuario == null) {
      return const Scaffold(body: CargandoVista());
    }

    final ruta = GoRouterState.of(context).uri.path;
    final visibles = _visiblesPara(usuario.rol);
    final actual = _indiceActual(ruta, visibles);

    return Scaffold(
      drawer: _buildDrawer(context, ref, usuario, visibles, actual),
      body: SafeArea(
        child: Row(
          children: [
            // Sidebar fijo en pantallas anchas (equivalente al sidebar web).
            if (MediaQuery.of(context).size.width >= 992)
              _buildSidebar(context, ref, usuario, visibles, actual),
            Expanded(
              child: Column(
                children: [
                  _buildTopBar(
                    context,
                    ref,
                    usuario,
                    _secciones[actual].titulo,
                  ),
                  Expanded(
                    child: KeyedSubtree(key: ValueKey(ruta), child: child),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(
    BuildContext context,
    WidgetRef ref,
    UsuarioApp usuario,
    String titulo,
  ) {
    final ancho = MediaQuery.sizeOf(context).width;
    final compacto = ancho < 700;

    return Container(
      color: ctFondo2,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          if (ancho < 992)
            Builder(
              builder: (context) => IconButton(
                tooltip: 'Abrir menú',
                icon: const Icon(Icons.menu_rounded, color: ctTextoSuave),
                onPressed: () => Scaffold.of(context).openDrawer(),
              ),
            ),
          if (ancho < 992) const SizedBox(width: 4),
          Expanded(
            child: Text(
              titulo,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: '${usuario.nombre}\n${usuario.rol.etiqueta}',
            child: Avatar(iniciales: usuario.iniciales),
          ),
          if (!compacto) ...[
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 180),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    usuario.nombre,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    usuario.rol.etiqueta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10.5, color: ctTextoMudo),
                  ),
                ],
              ),
            ),
          ],
          IconButton(
            icon: const Icon(
              Icons.logout_rounded,
              color: ctTextoSuave,
              size: 20,
            ),
            tooltip: 'Cerrar sesión',
            onPressed: () =>
                ref.read(authControllerProvider.notifier).cerrarSesion(),
          ),
        ],
      ),
    );
  }

  Widget _marca() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              gradient: ctGradiente,
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(
              Icons.dns_rounded,
              color: Color(0xFF04241F),
              size: 22,
            ),
          ),
          const SizedBox(width: 10),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Control TI',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
              Text(
                'EQUIPOS',
                style: TextStyle(
                  fontSize: 8.5,
                  letterSpacing: 2,
                  fontWeight: FontWeight.w700,
                  color: ctTextoMudo,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _itemNav(
    BuildContext context,
    int indice,
    bool activo, {
    bool drawer = false,
  }) {
    final seccion = _secciones[indice];
    return InkWell(
      onTap: () {
        if (drawer) Navigator.of(context).pop();
        context.go(seccion.ruta);
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          gradient: activo ? ctGradiente : null,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          children: [
            Icon(
              seccion.icono,
              size: 19,
              color: activo ? const Color(0xFF04241F) : ctTextoSuave,
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                seccion.etiqueta,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: activo ? const Color(0xFF04241F) : ctTextoSuave,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _botonSalir(BuildContext context, WidgetRef ref) {
    return InkWell(
      onTap: () => ref.read(authControllerProvider.notifier).cerrarSesion(),
      child: const Padding(
        padding: EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(Icons.logout_rounded, size: 19, color: ctTextoSuave),
            SizedBox(width: 11),
            Text(
              'Cerrar sesión',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: ctTextoSuave,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSidebar(
    BuildContext context,
    WidgetRef ref,
    UsuarioApp usuario,
    List<int> visibles,
    int actual,
  ) {
    return Container(
      width: 250,
      color: ctFondo2,
      child: SafeArea(
        child: Column(
          children: [
            _marca(),
            const Padding(
              padding: EdgeInsets.fromLTRB(28, 10, 0, 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'SECCIONES',
                  style: TextStyle(
                    fontSize: 9.5,
                    letterSpacing: 2,
                    fontWeight: FontWeight.w700,
                    color: ctTextoMudo,
                  ),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  for (final indice in visibles)
                    _itemNav(context, indice, indice == actual),
                ],
              ),
            ),
            Container(
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: ctBorde)),
              ),
              child: _botonSalir(context, ref),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawer(
    BuildContext context,
    WidgetRef ref,
    UsuarioApp usuario,
    List<int> visibles,
    int actual,
  ) {
    return Drawer(
      backgroundColor: ctFondo2,
      child: SafeArea(
        child: Column(
          children: [
            _marca(),
            const Divider(color: ctBorde),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  for (final indice in visibles)
                    _itemNav(context, indice, indice == actual, drawer: true),
                ],
              ),
            ),
            Container(
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: ctBorde)),
              ),
              child: _botonSalir(context, ref),
            ),
          ],
        ),
      ),
    );
  }
}
