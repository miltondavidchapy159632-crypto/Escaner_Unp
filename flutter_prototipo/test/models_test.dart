import 'package:flutter_test/flutter_test.dart';
import 'package:ticontrol_flutter/models/models.dart';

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
        responsable: 'Ana Pérez',
        fechaEntrega: '2026-01-01',
        fechaPrevista: '2026-02-01',
      );

      expect(asignacion.activa, isTrue);
    });
  });
}
