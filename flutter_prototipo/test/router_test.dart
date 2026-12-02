import 'package:flutter_test/flutter_test.dart';
import 'package:ticontrol_flutter/core/router/app_router.dart';
import 'package:ticontrol_flutter/features/auth/domain/auth_state.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';

void main() {
  UsuarioApp usuario(RolUsuario rol) => UsuarioApp(
    username: rol.codigo.toLowerCase(),
    nombre: rol.etiqueta,
    rol: rol,
  );

  String? redirigir(RolUsuario rol, String ruta) => redirigirRuta(
    auth: AuthState.authenticated(usuario(rol)),
    location: ruta,
  );

  group('guardias de rutas por rol', () {
    test('el solicitante puede abrir inventario y ficha de equipo', () {
      expect(redirigir(RolUsuario.solicitante, '/panel/equipos'), isNull);
      expect(redirigir(RolUsuario.solicitante, '/equipo/TI-001'), isNull);
    });

    test('solo el solicitante abre Mis equipos', () {
      expect(redirigir(RolUsuario.solicitante, '/panel/mis-equipos'), isNull);
      expect(
        redirigir(RolUsuario.tecnico, '/panel/mis-equipos'),
        '/panel/dashboard',
      );
      expect(
        redirigir(RolUsuario.admin, '/panel/mis-equipos'),
        '/panel/dashboard',
      );
    });

    test('el solicitante no abre mantenimiento ni administración', () {
      expect(
        redirigir(RolUsuario.solicitante, '/panel/mantenimiento'),
        '/panel/dashboard',
      );
      expect(
        redirigir(RolUsuario.solicitante, '/panel/asignaciones'),
        '/panel/dashboard',
      );
      expect(
        redirigir(RolUsuario.solicitante, '/panel/usuarios'),
        '/panel/dashboard',
      );
    });

    test('el administrador conserva acceso administrativo', () {
      expect(redirigir(RolUsuario.admin, '/panel/asignaciones'), isNull);
      expect(redirigir(RolUsuario.admin, '/panel/usuarios'), isNull);
      expect(redirigir(RolUsuario.admin, '/panel/mantenimiento'), isNull);
    });

    test('una sesión desconocida o cerrada se dirige a su pantalla', () {
      expect(
        redirigirRuta(
          auth: const AuthState.unknown(),
          location: '/panel/equipos',
        ),
        '/splash',
      );
      expect(
        redirigirRuta(
          auth: const AuthState.unauthenticated(),
          location: '/panel/equipos',
        ),
        '/login',
      );
    });
  });
}
