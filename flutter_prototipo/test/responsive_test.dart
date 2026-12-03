import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/features/auth/domain/auth_state.dart';
import 'package:ticontrol_flutter/features/auth/presentation/auth_controller.dart';
import 'package:ticontrol_flutter/features/auth/presentation/login_screen.dart';
import 'package:ticontrol_flutter/features/dashboard/data/dashboard_repository.dart';
import 'package:ticontrol_flutter/features/dashboard/domain/dashboard_stats.dart';
import 'package:ticontrol_flutter/features/dashboard/presentation/dashboard_screen.dart';
import 'package:ticontrol_flutter/features/shell/presentation/home_shell.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';
import 'package:ticontrol_flutter/shared/widgets/server_config_dialog.dart';

void main() {
  testWidgets('login no desborda en telefono con texto grande', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(
            () => _AuthFalso(const AuthState.unauthenticated()),
          ),
        ],
        child: MaterialApp(
          theme: buildTemaOscuro(),
          home: const LoginScreen(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('dialogo de servidor no desborda en telefono', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: buildTemaOscuro(),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => const ServerConfigDialog(),
                ),
                child: const Text('Abrir'),
              ),
            ),
          ),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!,
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('dashboard no desborda en telefono con texto grande', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(
            () => _AuthFalso(
              AuthState.authenticated(
                UsuarioApp(
                  username: 'admin',
                  nombre: 'Administrador de TecnologÃƒÂ­as de InformaciÃƒÂ³n',
                  rol: RolUsuario.admin,
                ),
              ),
            ),
          ),
          dashboardStatsProvider.overrideWith(
            (ref) async => const DashboardStats(
              equipos: 10,
              operativos: 8,
              reparacion: 2,
              baja: 0,
              porcentajeOperativo: 80,
              porTipo: {'LAPTOP': 5, 'DESKTOP': 5},
            ),
          ),
        ],
        child: MaterialApp(
          theme: buildTemaOscuro(),
          home: const Scaffold(body: DashboardScreen()),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('home shell no desborda en telefono con texto grande', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final router = GoRouter(
      initialLocation: '/panel/dashboard',
      routes: [
        GoRoute(
          path: '/panel/dashboard',
          builder: (context, state) =>
              const Scaffold(body: HomeShell(child: SizedBox.expand())),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(
            () => _AuthFalso(
              AuthState.authenticated(
                UsuarioApp(
                  username: 'admin',
                  nombre: 'Administrador de TecnologÃƒÂ­as de InformaciÃƒÂ³n',
                  rol: RolUsuario.admin,
                ),
              ),
            ),
          ),
        ],
        child: MaterialApp.router(
          theme: buildTemaOscuro(),
          routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}

class _AuthFalso extends AuthController {
  _AuthFalso(this.estado);

  final AuthState estado;

  @override
  AuthState build() => estado;
}
