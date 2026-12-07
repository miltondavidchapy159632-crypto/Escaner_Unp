import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/features/catalogos/presentation/facultades_screen.dart';
import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/features/auditoria/presentation/auditoria_screen.dart';
import 'package:ticontrol_flutter/features/auditoria/presentation/usuario_auditoria_detalle_screen.dart';
import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/features/asignaciones/presentation/asignacion_detalle_screen.dart';
import 'package:ticontrol_flutter/features/asignaciones/presentation/asignaciones_screen.dart';
import 'package:ticontrol_flutter/features/asignaciones/presentation/mis_equipos_screen.dart';
import 'package:ticontrol_flutter/features/auth/domain/auth_state.dart';
import 'package:ticontrol_flutter/features/auth/presentation/login_screen.dart';
import 'package:ticontrol_flutter/features/dashboard/presentation/dashboard_screen.dart';
import 'package:ticontrol_flutter/features/dashboard/presentation/estadisticas_screen.dart';
import 'package:ticontrol_flutter/features/equipos/presentation/equipo_detalle_screen.dart';
import 'package:ticontrol_flutter/features/equipos/presentation/equipos_screen.dart';
import 'package:ticontrol_flutter/features/escaner/presentation/escaner_screen.dart';
import 'package:ticontrol_flutter/features/mantenimiento/presentation/mantenimiento_detalle_screen.dart';
import 'package:ticontrol_flutter/features/mantenimiento/presentation/mantenimiento_screen.dart';
import 'package:ticontrol_flutter/features/perfil/presentation/perfil_screen.dart';
import 'package:ticontrol_flutter/features/shell/presentation/home_shell.dart';
import 'package:ticontrol_flutter/features/solicitudes/presentation/solicitud_detalle_screen.dart';
import 'package:ticontrol_flutter/features/solicitudes/presentation/solicitudes_screen.dart';
import 'package:ticontrol_flutter/features/splash/presentation/splash_screen.dart';
import 'package:ticontrol_flutter/features/usuarios/presentation/usuario_detalle_screen.dart';
import 'package:ticontrol_flutter/features/usuarios/presentation/usuarios_screen.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';

final _raizNavigatorKey = GlobalKey<NavigatorState>();

String? redirigirRuta({required AuthState auth, required String location}) {
  if (auth.status == AuthStatus.unknown) {
    return location == '/splash' ? null : '/splash';
  }

  if (auth.status == AuthStatus.unauthenticated) {
    return location == '/login' ? null : '/login';
  }

  if (location == '/login' || location == '/splash') {
    return '/panel/dashboard';
  }

  final rol = auth.user?.rol;
  if (rol == null) return '/login';

  final esAdmin = rol == RolUsuario.admin;
  final esTecnico = rol == RolUsuario.tecnico;
  final esSolicitante = rol == RolUsuario.solicitante;

  final soloAdmin =
      location.startsWith('/panel/asignaciones') ||
      location.startsWith('/asignacion/') ||
      location.startsWith('/panel/usuarios') ||
      location.startsWith('/panel/facultades') ||
      location.startsWith('/panel/estadisticas') ||
      location.startsWith('/panel/auditoria') ||
      location.startsWith('/usuario/');
  if (soloAdmin && !esAdmin) return '/panel/dashboard';

  final requiereMantenimiento =
      location.startsWith('/panel/mantenimiento') ||
      location.startsWith('/mantenimiento/');
  if (requiereMantenimiento && !(esAdmin || esTecnico)) {
    return '/panel/dashboard';
  }

  if (location == '/panel/mis-equipos' && !esSolicitante) {
    return '/panel/dashboard';
  }

  return null;
}

/// Rutas y guardias de rol del cliente Flutter.
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen<AuthState>(authControllerProvider, (_, __) {
    refresh.value++;
  });

  final router = GoRouter(
    navigatorKey: _raizNavigatorKey,
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      return redirigirRuta(
        auth: ref.read(authControllerProvider),
        location: state.matchedLocation,
      );
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(path: '/panel', redirect: (context, state) => '/panel/dashboard'),
      ShellRoute(
        builder: (context, state, child) => HomeShell(child: child),
        routes: [
          GoRoute(
            path: '/panel/dashboard',
            builder: (context, state) => const DashboardScreen(),
          ),
          GoRoute(
            path: '/panel/auditoria',
            builder: (context, state) => const AuditoriaScreen(),
            routes: [
              GoRoute(
                path: 'usuarios/:username',
                builder: (context, state) => UsuarioAuditoriaDetalleScreen(
                  username: state.pathParameters['username'] ?? '',
                ),
              ),
            ],
          ),
          GoRoute(
            path: '/panel/estadisticas',
            builder: (context, state) => const EstadisticasScreen(),
          ),
          GoRoute(
            path: '/panel/perfil',
            builder: (context, state) => const PerfilScreen(),
          ),
          GoRoute(
            path: '/panel/equipos',
            builder: (context, state) => const EquiposScreen(),
          ),
          GoRoute(
            path: '/panel/mis-equipos',
            builder: (context, state) => const MisEquiposScreen(),
          ),
          GoRoute(
            path: '/panel/asignaciones',
            builder: (context, state) => const AsignacionesScreen(),
          ),
          GoRoute(
            path: '/panel/mantenimiento',
            builder: (context, state) => const MantenimientoScreen(),
          ),
          GoRoute(
            path: '/panel/solicitudes',
            builder: (context, state) => const SolicitudesScreen(),
          ),
          GoRoute(
            path: '/panel/escaner',
            builder: (context, state) => const EscanerScreen(),
          ),
          GoRoute(
            path: '/panel/facultades',
            builder: (context, state) => const FacultadesScreen(),
          ),
          GoRoute(
            path: '/panel/usuarios',
            builder: (context, state) => const UsuariosScreen(),
          ),
        ],
      ),
      GoRoute(
        path: '/solicitud/:id',
        builder: (context, state) {
          final id = int.tryParse(state.pathParameters['id'] ?? '');
          if (id == null || id <= 0) {
            return const Scaffold(
              body: Center(child: Text('Solicitud no válida.')),
            );
          }
          return SolicitudDetalleScreen(id: id);
        },
      ),
      GoRoute(
        path: '/mantenimiento/:id',
        builder: (context, state) {
          final id = int.tryParse(state.pathParameters['id'] ?? '');
          if (id == null || id <= 0) {
            return const Scaffold(
              body: Center(child: Text('Intervención no válida.')),
            );
          }
          return MantenimientoDetalleScreen(id: id);
        },
      ),
      GoRoute(
        path: '/asignacion/:id',
        builder: (context, state) {
          final id = int.tryParse(state.pathParameters['id'] ?? '');
          if (id == null || id <= 0) {
            return const Scaffold(
              body: Center(child: Text('Asignación no válida.')),
            );
          }
          return AsignacionDetalleScreen(id: id);
        },
      ),
      GoRoute(
        path: '/usuario/:username',
        builder: (context, state) => UsuarioDetalleScreen(
          username: state.pathParameters['username'] ?? '',
        ),
      ),
      GoRoute(
        path: '/equipo/:codigo',
        builder: (context, state) {
          return EquipoDetalleScreen(
            codigo: state.pathParameters['codigo'] ?? '',
          );
        },
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('Control TI')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.explore_off_rounded, color: ctPeligro, size: 38),
              const SizedBox(height: 10),
              const Text(
                'No se encontró la pantalla solicitada.',
                textAlign: TextAlign.center,
                style: TextStyle(color: ctTextoSuave),
              ),
              const SizedBox(height: 14),
              OutlinedButton(
                onPressed: () => context.go('/panel/dashboard'),
                child: const Text('Volver al panel'),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});
