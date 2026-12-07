import 'package:flutter_test/flutter_test.dart';
import 'package:ticontrol_flutter/core/network/api_response.dart';
import 'package:ticontrol_flutter/core/network/client_info.dart';
import 'package:ticontrol_flutter/core/router/app_router.dart';
import 'package:ticontrol_flutter/features/auditoria/domain/evento_auditoria.dart';
import 'package:ticontrol_flutter/features/auditoria/domain/usuario_auditoria.dart';
import 'package:ticontrol_flutter/features/auth/domain/auth_state.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';

void main() {
  test('parsea el resumen de auditoría de usuarios', () {
    final datos = UsuariosAuditoriaDatos(
      resumen: ResumenUsuariosAuditoria.fromJson(const {
        'totalUsuarios': 9,
        'conSesionActiva': 2,
        'accionesPeriodo': 15,
      }),
      pagina: const Pagina(count: 1, results: [], next: null, previous: null),
    );
    expect(datos.resumen.totalUsuarios, 9);
    expect(datos.resumen.conSesionActiva, 2);
    expect(datos.resumen.accionesPeriodo, 15);
  });

  test('parsea usuario, sesión y evento de la bitácora', () {
    final usuario = UsuarioAuditoria.fromJson(const {
      'username': 'admin',
      'nombre': 'Administrador TI',
      'email': 'admin@ticontrol.local',
      'rol': 'ADMIN',
      'rolLabel': 'Administrador',
      'facultad': 'Ingeniería',
      'activo': true,
      'ultimoAcceso': '2026-12-04T15:46:00-05:00',
      'ultimaActividad': '2026-12-04T15:46:12-05:00',
      'ultimaIp': '192.168.100.25',
      'ultimoDispositivo': 'Chrome 131 · Windows 10/11',
      'sesionesActivas': 1,
      'acciones': 4,
      'ultimaAccion': 'Inicio de sesión',
      'fechaRegistro': '2026-11-28T17:16:00-05:00',
    });
    expect(usuario.username, 'admin');
    expect(usuario.activo, isTrue);
    expect(usuario.sesionesActivas, 1);
    expect(fechaHoraAuditoria(usuario.ultimoAcceso), '04/12/2026 15:46');

    final sesion = SesionAuditoria.fromJson(const {
      'id': 4,
      'iniciadaEn': '2026-12-04T15:46:00-05:00',
      'cerradaEn': '2026-12-04T16:01:00-05:00',
      'duracionSegundos': 900,
      'origen': 'FLUTTER_ANDROID',
      'origenLabel': 'App Android',
      'estado': 'CERRADA',
    });
    expect(sesion.origen, 'FLUTTER_ANDROID');
    expect(sesion.duracionSegundos, 900);
    expect(duracionAuditoria(sesion.duracionSegundos), '15m 0s');

    final evento = EventoAuditoria.fromJson(const {
      'fecha': '2026-12-04T15:46:12-05:00',
      'modulo': 'AUTH',
      'moduloLabel': 'Autenticación',
      'accion': 'LOGIN',
      'accionLabel': 'Inicio de sesión',
      'resultado': 'EXITO',
      'resultadoLabel': 'Éxito',
      'ip': '192.168.100.25',
      'dispositivo': 'Chrome 131 · Windows 10/11',
    });
    expect(evento.accionLabel, 'Inicio de sesión');
    expect(evento.resultadoLabel, 'Éxito');
    expect(evento.ip, '192.168.100.25');
  });

  test('el detalle de auditoría solo es accesible para administradores', () {
    UsuarioApp usuario(RolUsuario rol) => UsuarioApp(
      username: rol.codigo.toLowerCase(),
      nombre: rol.etiqueta,
      rol: rol,
    );

    String? redirigir(RolUsuario rol, String ruta) => redirigirRuta(
      auth: AuthState.authenticated(usuario(rol)),
      location: ruta,
    );

    expect(
      redirigir(RolUsuario.tecnico, '/panel/auditoria/usuarios/admin'),
      '/panel/dashboard',
    );
    expect(
      redirigir(RolUsuario.solicitante, '/panel/auditoria/usuarios/admin'),
      '/panel/dashboard',
    );
    expect(
      redirigir(RolUsuario.admin, '/panel/auditoria/usuarios/admin'),
      isNull,
    );
  });

  test('las cabeceras de cliente identifican a Flutter', () {
    expect(ClientInfo.headers['X-Client'], 'flutter');
    expect(ClientInfo.headers['X-Client-Platform'], isNotEmpty);
    expect(ClientInfo.headers['X-Device-Name'], isNotEmpty);
    expect(ClientInfo.headers['X-Device-Os'], isNotEmpty);
  });
}
