import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ticontrol_flutter/features/usuarios/data/usuarios_repository.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';

void main() {
  group('modelos del prototipo', () {
    test('el rol técnico tiene la etiqueta esperada', () {
      expect(RolUsuario.tecnico.etiqueta, 'Técnico');
      expect(RolUsuario.admin.etiqueta, 'Administrador');
    });

    test('la descripción del equipo omite campos vacíos', () {
      final equipo = Equipo(
        codigo: 'TI-001',
        tipo: 'Laptop',
        marca: 'Lenovo',
        modelo: 'ThinkPad',
        serie: '',
        fechaAdquisicion: '2026-01-01',
        estado: EstadoEquipo.operativo,
        ubicacion: 'Laboratorio 1',
      );

      expect(equipo.descripcion, 'Laptop Lenovo ThinkPad');
      expect(equipo.codigo, 'TI-001');
    });

    test('una asignación sin fecha de devolución está activa', () {
      final asignacion = Asignacion(
        equipoCodigo: 'TI-001',
        responsableNombre: 'Ana Pérez',
        fechaEntrega: '2026-01-01',
        fechaPrevista: '2026-02-01',
      );

      expect(asignacion.activa, isTrue);
    });

    test('la asignación lee el contrato nuevo de responsable', () {
      final asignacion = Asignacion.fromJson({
        'id': 12,
        'equipoCodigo': 'TI-001',
        'responsableId': 7,
        'responsableNombre': 'Ana Pérez',
        'responsableUsername': 'aperez',
        'responsableDetalle': 'Ana Pérez · @aperez',
        'fechaEntrega': '2026-01-01T10:00:00Z',
        'fechaPrevista': '2026-02-01',
        'fechaDevolucion': null,
        // Las claves antiguas ya no forman parte del contrato.
        'empleadoId': 99,
        'empleadoNombre': 'Dato obsoleto',
        'areaNombre': 'Área obsoleta',
      });

      expect(asignacion.responsableId, 7);
      expect(asignacion.responsableNombre, 'Ana Pérez');
      expect(asignacion.responsableUsername, 'aperez');
      expect(asignacion.responsable, 'Ana Pérez · @aperez');
      expect(asignacion.fechaEntrega, '01/01/2026');
      expect(asignacion.activa, isTrue);
    });

    test('una asignación histórica conserva el nombre sin cuenta', () {
      final asignacion = Asignacion.fromJson({
        'equipoCodigo': 'TI-002',
        'responsableId': null,
        'responsableNombre': 'Responsable Histórico',
        'responsableUsername': null,
        'responsableDetalle': 'Cuenta eliminada',
        'fechaEntrega': '2025-01-10',
        'fechaPrevista': null,
        'fechaDevolucion': '2025-02-10',
      });

      expect(asignacion.responsableId, isNull);
      expect(asignacion.responsable, 'Responsable Histórico');
      expect(asignacion.activa, isFalse);
    });

    test('el usuario ya no expone datos laborales', () {
      final usuario = UsuarioApp.fromJson({
        'id': 5,
        'username': 'aperez',
        'nombre': 'Ana Pérez',
        'rol': 'SOLICITANTE',
        'activo': true,
        'facultadId': 1,
        'facultadNombre': 'Facultad de Ingeniería',
        'facultades': [
          {'id': 1, 'nombre': 'Facultad de Ingeniería'},
        ],
        'empleadoId': 44,
        'empleadoNombre': 'Dato obsoleto',
      });

      expect(usuario.esSolicitante, isTrue);
      expect(usuario.facultadId, 1);
      expect(usuario.facultades.single.id, 1);
    });

    test('un rol desconocido se rechaza en lugar de asumir técnico', () {
      expect(
        () => UsuarioApp.fromJson({
          'username': 'cuenta-invalida',
          'nombre': 'Cuenta inválida',
          'rol': 'SUPERVISOR',
        }),
        throwsFormatException,
      );
    });

    test('el mantenimiento separa técnico y registrador', () {
      final mantenimiento = Mantenimiento.fromJson({
        'equipoCodigo': 'TI-001',
        'tecnico': 'tecnico',
        'tecnicoNombre': 'Técnico responsable',
        'registradoPor': 'admin',
        'registradoPorNombre': 'Administrador',
        'tipoCodigo': 'REVISION',
        'resultadoCodigo': 'OPERATIVO',
        'fecha': '2026-01-01',
        'descripcion': 'Revisión preventiva',
      });

      expect(mantenimiento.tecnicoNombre, 'Técnico responsable');
      expect(mantenimiento.registradoPorNombre, 'Administrador');
    });
  });

  group('responsables de asignaciones', () {
    final equipo = Equipo(
      codigo: 'TI-001',
      tipo: 'Laptop',
      marca: 'Lenovo',
      modelo: 'ThinkPad',
      serie: 'SN-001',
      fechaAdquisicion: '2026-01-01',
      estado: EstadoEquipo.operativo,
      ubicacion: 'Laboratorio 1',
      facultadId: 1,
      facultadNombre: 'Facultad de Ingeniería',
    );

    test('solo acepta solicitantes activos de la misma facultad', () {
      final valido = UsuarioApp(
        id: 5,
        username: 'aperez',
        nombre: 'Ana Pérez',
        rol: RolUsuario.solicitante,
        facultadId: 1,
      );
      final inactivo = UsuarioApp(
        id: 6,
        username: 'inactivo',
        nombre: 'Cuenta Inactiva',
        rol: RolUsuario.solicitante,
        activo: false,
        facultadId: 1,
      );
      final tecnico = UsuarioApp(
        id: 2,
        username: 'tecnico',
        nombre: 'Técnico',
        rol: RolUsuario.tecnico,
        facultadId: 1,
      );
      final otraFacultad = UsuarioApp(
        id: 7,
        username: 'otra',
        nombre: 'Otra Facultad',
        rol: RolUsuario.solicitante,
        facultades: const [
          FacultadResumen(id: 2, nombre: 'Facultad de Educación'),
        ],
      );

      expect(solicitantePuedeResponsabilizar(valido, equipo), isTrue);
      expect(solicitantePuedeResponsabilizar(inactivo, equipo), isFalse);
      expect(solicitantePuedeResponsabilizar(tecnico, equipo), isFalse);
      expect(solicitantePuedeResponsabilizar(otraFacultad, equipo), isFalse);
    });

    test('no sustituye la facultad directa por coberturas o nombres', () {
      final sinFacultadDirecta = UsuarioApp(
        id: 8,
        username: 'sin-facultad',
        nombre: 'Sin facultad directa',
        rol: RolUsuario.solicitante,
        facultadNombre: equipo.facultadNombre,
        facultades: [FacultadResumen(id: 1, nombre: equipo.facultadNombre)],
      );
      final equipoSinId = Equipo(
        codigo: 'TI-002',
        tipo: 'Laptop',
        marca: 'Lenovo',
        modelo: 'ThinkPad',
        serie: '',
        fechaAdquisicion: '2026-01-01',
        estado: EstadoEquipo.operativo,
        ubicacion: 'Laboratorio 1',
        facultadNombre: equipo.facultadNombre,
      );

      expect(
        solicitantePuedeResponsabilizar(sinFacultadDirecta, equipo),
        isFalse,
      );
      expect(
        solicitantePuedeResponsabilizar(
          UsuarioApp(
            id: 9,
            username: 'aperez',
            nombre: 'Ana Pérez',
            rol: RolUsuario.solicitante,
            facultadId: 1,
          ),
          equipoSinId,
        ),
        isFalse,
      );
    });

    test(
      'el proveedor de solicitantes excluye inactivos y otros roles',
      () async {
        final usuarios = [
          UsuarioApp(
            id: 1,
            username: 'activo',
            nombre: 'Solicitante Activo',
            rol: RolUsuario.solicitante,
          ),
          UsuarioApp(
            username: 'inactivo',
            nombre: 'Solicitante Inactivo',
            rol: RolUsuario.solicitante,
            activo: false,
          ),
          UsuarioApp(
            username: 'tecnico',
            nombre: 'Técnico',
            rol: RolUsuario.tecnico,
          ),
        ];
        final container = ProviderContainer(
          overrides: [
            solicitantesProvider.overrideWith((ref) async => usuarios),
          ],
        );
        addTearDown(container.dispose);

        final solicitantes = await container.read(
          solicitantesActivosProvider.future,
        );
        expect(solicitantes.map((usuario) => usuario.username), ['activo']);
      },
    );
  });
}
