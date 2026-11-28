import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/features/asignaciones/presentation/asignaciones_screen.dart';
import 'package:ticontrol_flutter/features/auth/domain/auth_state.dart';
import 'package:ticontrol_flutter/features/auth/presentation/login_screen.dart';
import 'package:ticontrol_flutter/features/dashboard/presentation/dashboard_screen.dart';
import 'package:ticontrol_flutter/features/equipos/presentation/equipo_detalle_screen.dart';
import 'package:ticontrol_flutter/features/equipos/presentation/equipos_screen.dart';
import 'package:ticontrol_flutter/features/escaner/presentation/escaner_screen.dart';
import 'package:ticontrol_flutter/features/mantenimiento/presentation/mantenimiento_screen.dart';
import 'package:ticontrol_flutter/features/shell/presentation/home_shell.dart';
import 'package:ticontrol_flutter/features/solicitudes/presentation/solicitudes_screen.dart';
import 'package:ticontrol_flutter/features/splash/presentation/splash_screen.dart';
import 'package:ticontrol_flutter/features/usuarios/presentation/usuarios_screen.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';

final _raizNavigatorKey = GlobalKey<NavigatorState>();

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
      final auth = ref.read(authControllerProvider);
      final location = state.matchedLocation;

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

      final soloAdmin = location.startsWith('/panel/asignaciones') ||
          location.startsWith('/panel/usuarios');
      if (soloAdmin && !esAdmin) return '/panel/dashboard';

      final requiereEquipos = location.startsWith('/panel/equipos') ||
          location.startsWith('/panel/mantenimiento') ||
          location.startsWith('/equipo/');
      if (requiereEquipos && !(esAdmin || esTecnico)) {
        return '/panel/dashboard';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/panel',
        redirect: (context, state) => '/panel/dashboard',
      ),
      ShellRoute(
        builder: (context, state, child) => HomeShell(child: child),
        routes: [
          GoRoute(
            path: '/panel/dashboard',
            builder: (context, state) => const DashboardScreen(),
          ),
          GoRoute(
            path: '/panel/equipos',
            builder: (context, state) => const EquiposScreen(),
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
            path: '/panel/usuarios',
            builder: (context, state) => const UsuariosScreen(),
          ),
        ],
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
              Text(
                'No se encontró la pantalla solicitada.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: ctTextoSuave),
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
