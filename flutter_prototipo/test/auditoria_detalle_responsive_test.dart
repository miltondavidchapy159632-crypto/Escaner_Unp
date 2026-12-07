import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ticontrol_flutter/core/network/api_response.dart';
import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/features/auditoria/data/auditoria_repository.dart';
import 'package:ticontrol_flutter/features/auditoria/domain/evento_auditoria.dart';
import 'package:ticontrol_flutter/features/auditoria/domain/usuario_auditoria.dart';
import 'package:ticontrol_flutter/features/auditoria/presentation/usuario_auditoria_detalle_screen.dart';
import 'package:ticontrol_flutter/features/auditoria/presentation/usuarios_auditoria_screen.dart';

void main() {
  testWidgets('el detalle de auditoría no desborda en un teléfono', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const detalle = UsuarioAuditoriaDetalle(
      usuario: UsuarioAuditoria(
        username: 'admin',
        nombre: 'Administrador de Tecnologías de Información',
        email: 'admin@ticontrol.local',
        rol: 'ADMIN',
        rolLabel: 'Administrador',
        facultad: 'Facultad de Ingeniería',
        activo: true,
        ultimoAcceso: '2026-12-04T15:46:00-05:00',
        ultimaActividad: '2026-12-04T15:46:00-05:00',
        ultimaIp: '192.168.100.25',
        ultimoDispositivo: 'Chrome 131 · Windows 10/11',
        sesionesActivas: 1,
        acciones: 2,
        ultimaAccion: 'Actualizó un equipo',
        fechaRegistro: '2026-11-28T17:16:00-05:00',
      ),
      resumen: ResumenUsuarioAuditoria(
        sesiones: 1,
        sesionesActivas: 1,
        acciones: 2,
        ultimaActividad: '2026-12-04T15:46:00-05:00',
        ultimaIp: '192.168.100.25',
        ultimoDispositivo: 'Chrome 131 · Windows 10/11',
      ),
    );

    const sesion = SesionAuditoria(
      id: 1,
      iniciadaEn: '2026-12-04T15:46:00-05:00',
      ultimaActividad: '2026-12-04T15:46:00-05:00',
      cerradaEn: '',
      duracionSegundos: null,
      ip: '192.168.100.25',
      origen: 'WEB',
      origenLabel: 'Web',
      dispositivo: 'Chrome 131 · Windows 10/11',
      navegador: 'Chrome 131',
      sistemaOperativo: 'Windows 10/11',
      appVersion: '',
      estado: 'ACTIVA',
      motivoCierre: '',
      motivoCierreLabel: '',
    );

    const evento = EventoAuditoria(
      fecha: '04/12/2026 15:46',
      modulo: 'AUTH',
      moduloLabel: 'Autenticación',
      accion: 'LOGIN',
      referencia: 'admin',
      detalle: 'Inició sesión desde la web.',
      responsable: 'Administrador',
      resultado: 'EXITO',
      facultad: '',
      accionLabel: 'Inicio de sesión',
      resultadoLabel: 'Éxito',
      ip: '192.168.100.25',
      dispositivo: 'Chrome 131 · Windows 10/11',
      sesionId: 1,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          usuarioAuditoriaDetalleProvider.overrideWith(
            (ref, username) async => detalle,
          ),
          sesionesAuditoriaProvider.overrideWith(
            (ref, consulta) async =>
                const Pagina<SesionAuditoria>(count: 1, results: [sesion]),
          ),
          actividadAuditoriaProvider.overrideWith(
            (ref, consulta) async =>
                const Pagina<EventoAuditoria>(count: 1, results: [evento]),
          ),
        ],
        child: MaterialApp(
          theme: buildTemaOscuro(),
          home: const UsuarioAuditoriaDetalleScreen(username: 'admin'),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Actividad de @admin'), findsOneWidget);
    await tester.drag(find.byType(NestedScrollView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(find.text('Sesiones'), findsOneWidget);
    await tester.tap(find.text('Actividad'));
    await tester.pumpAndSettle();
    expect(find.text('Inicio de sesión'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('el listado de usuarios no desborda en un teléfono', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const usuario = UsuarioAuditoria(
      username: 'admin',
      nombre: 'Administrador de Tecnologías de Información',
      email: 'admin@ticontrol.local',
      rol: 'ADMIN',
      rolLabel: 'Administrador',
      facultad: 'Facultad de Ingeniería',
      activo: true,
      ultimoAcceso: '2026-12-04T15:46:00-05:00',
      ultimaActividad: '2026-12-04T15:46:00-05:00',
      ultimaIp: '192.168.100.25',
      ultimoDispositivo: 'Chrome 131 · Windows 10/11',
      sesionesActivas: 1,
      acciones: 2,
      ultimaAccion: 'Actualizó un equipo',
      fechaRegistro: '2026-11-28T17:16:00-05:00',
    );
    const datos = UsuariosAuditoriaDatos(
      resumen: ResumenUsuariosAuditoria(
        totalUsuarios: 1,
        conSesionActiva: 1,
        accionesPeriodo: 2,
      ),
      pagina: Pagina<UsuarioAuditoria>(count: 1, results: [usuario]),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          usuariosAuditoriaProvider.overrideWith(
            (ref, consulta) async => datos,
          ),
        ],
        child: MaterialApp(
          theme: buildTemaOscuro(),
          home: const Scaffold(body: UsuariosAuditoriaScreen()),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Usuarios listados'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.text('@admin'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
