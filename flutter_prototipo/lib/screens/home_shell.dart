import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../theme.dart';
import '../widgets/widgets.dart';
import 'asignaciones_screen.dart';
import 'dashboard_screen.dart';
import 'equipos_screen.dart';
import 'escaner_screen.dart';
import 'login_screen.dart';
import 'mantenimiento_screen.dart';
import 'solicitudes_screen.dart';
import 'usuarios_screen.dart';

/// Caparazón del panel: sidebar (drawer) oscuro + barra superior delgada.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.usuario});

  final UsuarioApp usuario;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _indice = 0;

  static const _titulos = [
    'Panel de control',
    'Inventario de equipos',
    'Asignación de equipos',
    'Mantenimiento',
    'Solicitudes de soporte',
    'Escáner de equipos',
    'Gestión de usuarios',
  ];

  static const _iconos = [
    Icons.speed_rounded,
    Icons.devices_rounded,
    Icons.swap_horiz_rounded,
    Icons.build_rounded,
    Icons.support_agent_rounded,
    Icons.qr_code_scanner_rounded,
    Icons.group_rounded,
  ];

  static const _secciones = [
    'Panel',
    'Equipos',
    'Asignaciones',
    'Mantenimiento',
    'Solicitudes',
    'Escáner',
    'Usuarios',
  ];

  bool get _esAdmin => widget.usuario.rol == RolUsuario.admin;
  bool get _esSolicitante => widget.usuario.rol == RolUsuario.solicitante;

  List<int> get _seccionesVisibles {
    if (_esAdmin) return [0, 1, 2, 3, 4, 5, 6];
    if (_esSolicitante) return [0, 4, 5];
    return [0, 1, 3, 4, 5];
  }

  Widget _pagina(int indice) {
    return switch (indice) {
      0 => DashboardScreen(esAdmin: _esAdmin, nombre: widget.usuario.nombre),
      1 => const EquiposScreen(),
      2 => const AsignacionesScreen(),
      3 => MantenimientoScreen(
          esAdmin: _esAdmin, tecnicoNombre: widget.usuario.nombre),
      4 => SolicitudesScreen(usuario: widget.usuario, solicitudes: const []),
      5 => const EscanerScreen(),
      6 => const UsuariosScreen(),
      _ => const SizedBox.shrink(),
    };
  }

  void _cerrarSesion() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visibles = _seccionesVisibles;
    final indice = _indice.clamp(0, visibles.length - 1);
    final titulo = _titulos[visibles[indice]];

    return Scaffold(
      drawer: _buildDrawer(visibles),
      body: Row(
        children: [
          // Sidebar fijo en pantallas anchas (equivalente al sidebar web).
          if (MediaQuery.of(context).size.width >= 992)
            _buildSidebar(visibles, indice),
          Expanded(
            child: Column(
              children: [
                _buildTopBar(titulo),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: KeyedSubtree(
                      key: ValueKey(visibles[indice]),
                      child: _pagina(visibles[indice]),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar(String titulo) {
    return Container(
      color: ctFondo2,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          if (MediaQuery.of(context).size.width < 992)
            Builder(
              builder: (context) => IconButton(
                icon: const Icon(Icons.menu_rounded, color: ctTextoSuave),
                onPressed: () => Scaffold.of(context).openDrawer(),
              ),
            ),
          if (MediaQuery.of(context).size.width < 992) const SizedBox(width: 4),
          Expanded(
            child: Text(
              titulo,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 8),
          Avatar(iniciales: widget.usuario.iniciales),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.usuario.nombre,
                style: const TextStyle(
                    fontSize: 12.5, fontWeight: FontWeight.w700),
              ),
              Text(
                widget.usuario.rol.etiqueta,
                style: const TextStyle(fontSize: 10.5, color: ctTextoMudo),
              ),
            ],
          ),
          IconButton(
            icon:
                const Icon(Icons.logout_rounded, color: ctTextoSuave, size: 20),
            tooltip: 'Cerrar sesión',
            onPressed: _cerrarSesion,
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
            child: const Icon(Icons.dns_rounded,
                color: Color(0xFF04241F), size: 22),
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

  Widget _itemNav(int indice, bool activo) {
    return InkWell(
      onTap: () {
        setState(() => _indice = indice);
        Navigator.of(context).pop();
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
              _iconos[indice],
              size: 19,
              color: activo ? const Color(0xFF04241F) : ctTextoSuave,
            ),
            const SizedBox(width: 11),
            Text(
              _secciones[indice],
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: activo ? const Color(0xFF04241F) : ctTextoSuave,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSidebar(List<int> visibles, int indice) {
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
                  for (var i = 0; i < visibles.length; i++)
                    _itemNav(visibles[i], i == indice),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: ctBorde)),
              ),
              child: InkWell(
                onTap: _cerrarSesion,
                child: const Row(
                  children: [
                    Icon(Icons.logout_rounded, size: 19, color: ctTextoSuave),
                    SizedBox(width: 11),
                    Text(
                      'Cerrar sesión',
                      style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: ctTextoSuave),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawer(List<int> visibles) {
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
                  for (var i = 0; i < visibles.length; i++)
                    _itemNav(visibles[i],
                        i == _indice.clamp(0, visibles.length - 1)),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: ctBorde)),
              ),
              child: InkWell(
                onTap: _cerrarSesion,
                child: const Row(
                  children: [
                    Icon(Icons.logout_rounded, size: 19, color: ctTextoSuave),
                    SizedBox(width: 11),
                    Text(
                      'Cerrar sesión',
                      style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: ctTextoSuave),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
