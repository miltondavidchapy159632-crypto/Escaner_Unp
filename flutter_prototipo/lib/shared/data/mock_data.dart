import 'package:ticontrol_flutter/shared/models/models.dart';

/// Datos de demostración del prototipo (espejo del seed_demo web).
/// Son listas mutables para que las pantallas del prototipo puedan
/// registrar intervenciones y usuarios en memoria durante la demo.
final List<UsuarioApp> usuariosMock = [
  UsuarioApp(
    id: 1,
    username: 'admin',
    nombre: 'Administrador TI',
    rol: RolUsuario.admin,
    facultadId: 1,
    facultadNombre: 'Facultad de Ingeniería',
    facultades: const [
      FacultadResumen(id: 1, nombre: 'Facultad de Ingeniería'),
    ],
  ),
  UsuarioApp(
    id: 2,
    username: 'tecnico',
    nombre: 'Luis García',
    rol: RolUsuario.tecnico,
    facultadId: 1,
    facultadNombre: 'Facultad de Ingeniería',
    facultades: const [
      FacultadResumen(id: 1, nombre: 'Facultad de Ingeniería'),
    ],
  ),
  UsuarioApp(
    id: 3,
    username: 'psanchez',
    nombre: 'Pedro Sánchez',
    rol: RolUsuario.tecnico,
    facultadId: 1,
    facultadNombre: 'Facultad de Ingeniería',
    facultades: const [
      FacultadResumen(id: 1, nombre: 'Facultad de Ingeniería'),
    ],
  ),
  UsuarioApp(
    id: 4,
    username: 'rdiaz',
    nombre: 'Rosa Díaz',
    rol: RolUsuario.tecnico,
    facultadId: 2,
    facultadNombre: 'Facultad de Educación',
    facultades: const [FacultadResumen(id: 2, nombre: 'Facultad de Educación')],
  ),
  UsuarioApp(
    id: 5,
    username: 'jperez',
    nombre: 'Juan Pérez',
    rol: RolUsuario.solicitante,
    facultadId: 1,
    facultadNombre: 'Facultad de Ingeniería',
    facultades: const [
      FacultadResumen(id: 1, nombre: 'Facultad de Ingeniería'),
    ],
  ),
  UsuarioApp(
    id: 6,
    username: 'mtorres',
    nombre: 'María Torres',
    rol: RolUsuario.solicitante,
    facultadId: 2,
    facultadNombre: 'Facultad de Educación',
    facultades: const [FacultadResumen(id: 2, nombre: 'Facultad de Educación')],
  ),
  UsuarioApp(
    id: 7,
    username: 'cruz',
    nombre: 'Carlos Ruiz',
    rol: RolUsuario.solicitante,
    facultadId: 1,
    facultadNombre: 'Facultad de Ingeniería',
    facultades: const [
      FacultadResumen(id: 1, nombre: 'Facultad de Ingeniería'),
    ],
  ),
  UsuarioApp(
    id: 8,
    username: 'alopez',
    nombre: 'Ana López',
    rol: RolUsuario.solicitante,
    facultadId: 2,
    facultadNombre: 'Facultad de Educación',
    facultades: const [FacultadResumen(id: 2, nombre: 'Facultad de Educación')],
  ),
  UsuarioApp(
    id: 9,
    username: 'inactivo',
    nombre: 'Cuenta Inactiva',
    rol: RolUsuario.solicitante,
    activo: false,
    facultadId: 1,
    facultadNombre: 'Facultad de Ingeniería',
    facultades: const [
      FacultadResumen(id: 1, nombre: 'Facultad de Ingeniería'),
    ],
  ),
];

final List<Equipo> equiposMock = [
  Equipo(
    codigo: 'TI-LAP-001',
    tipo: 'Laptop',
    marca: 'Lenovo',
    modelo: 'ThinkPad E14',
    serie: 'SN-LAP-1001',
    fechaAdquisicion: '15/03/2023',
    estado: EstadoEquipo.operativo,
    ubicacion: 'Laboratorio de TI',
    facultadId: 1,
    facultadNombre: 'Facultad de Ingeniería',
    responsable: 'Juan Pérez · @jperez',
    historial: [
      Mantenimiento(
        fecha: '15/05/2024',
        equipoCodigo: 'TI-LAP-001',
        tecnicoNombre: 'Luis García',
        tipo: TipoMantenimiento.actualizacion,
        descripcion:
            'Ampliación de RAM a 16 GB y actualización del sistema operativo.',
        resultado: EstadoEquipo.operativo,
      ),
    ],
  ),
  Equipo(
    codigo: 'TI-LAP-002',
    tipo: 'Laptop',
    marca: 'HP',
    modelo: 'ProBook 450',
    serie: 'SN-LAP-1002',
    fechaAdquisicion: '20/05/2023',
    estado: EstadoEquipo.enReparacion,
    ubicacion: 'Taller de TI',
    facultadId: 1,
    facultadNombre: 'Facultad de Ingeniería',
    observaciones: 'Pendiente cambio de batería.',
    historial: [
      Mantenimiento(
        fecha: '10/06/2024',
        equipoCodigo: 'TI-LAP-002',
        tecnicoNombre: 'Luis García',
        tipo: TipoMantenimiento.reparacion,
        descripcion: 'Fuente de poder reemplazada y prueba de arranque OK.',
        resultado: EstadoEquipo.enReparacion,
      ),
    ],
  ),
  Equipo(
    codigo: 'TI-PC-003',
    tipo: 'Computadora de escritorio',
    marca: 'Dell',
    modelo: 'OptiPlex 3080',
    serie: 'SN-PC-2003',
    fechaAdquisicion: '02/11/2022',
    estado: EstadoEquipo.operativo,
    ubicacion: 'Secretaría',
    facultadId: 2,
    facultadNombre: 'Facultad de Educación',
    historial: [
      Mantenimiento(
        fecha: '22/05/2024',
        equipoCodigo: 'TI-PC-003',
        tecnicoNombre: 'Pedro Sánchez',
        tipo: TipoMantenimiento.revision,
        descripcion: 'Revisión preventiva: limpieza interna y verificación de antivirus.',
        resultado: EstadoEquipo.operativo,
      ),
    ],
  ),
  Equipo(
    codigo: 'TI-MON-004',
    tipo: 'Monitor',
    marca: 'Samsung',
    modelo: 'S24C310',
    serie: 'SN-MON-3004',
    fechaAdquisicion: '10/01/2023',
    estado: EstadoEquipo.operativo,
    ubicacion: 'Biblioteca',
    facultadId: 2,
    facultadNombre: 'Facultad de Educación',
  ),
  Equipo(
    codigo: 'TI-IMP-005',
    tipo: 'Impresora',
    marca: 'Epson',
    modelo: 'EcoTank L3250',
    serie: 'SN-IMP-4005',
    fechaAdquisicion: '25/08/2022',
    estado: EstadoEquipo.dadoDeBaja,
    ubicacion: 'Almacén de baja',
    facultadId: 1,
    facultadNombre: 'Facultad de Ingeniería',
    observaciones: 'Costo de reparación superior al valor del equipo.',
    historial: [
      Mantenimiento(
        fecha: '30/04/2024',
        equipoCodigo: 'TI-IMP-005',
        tecnicoNombre: 'Rosa Díaz',
        tipo: TipoMantenimiento.reparacion,
        descripcion: 'Cabezal y rodillos dañados sin repuesto.',
        resultado: EstadoEquipo.dadoDeBaja,
      ),
    ],
  ),
  Equipo(
    codigo: 'TI-PRO-006',
    tipo: 'Proyector',
    marca: 'BenQ',
    modelo: 'MS560',
    serie: 'SN-PRO-5006',
    fechaAdquisicion: '01/09/2023',
    estado: EstadoEquipo.operativo,
    ubicacion: 'Aula de Ciencias',
    facultadId: 1,
    facultadNombre: 'Facultad de Ingeniería',
    historial: [
      Mantenimiento(
        fecha: '12/04/2024',
        equipoCodigo: 'TI-PRO-006',
        tecnicoNombre: 'Pedro Sánchez',
        tipo: TipoMantenimiento.limpieza,
        descripcion: 'Limpieza de filtros y lente, ajuste de enfoque.',
        resultado: EstadoEquipo.operativo,
      ),
    ],
  ),
  Equipo(
    codigo: 'TI-LAP-007',
    tipo: 'Laptop',
    marca: 'Acer',
    modelo: 'Aspire 5',
    serie: 'SN-LAP-1007',
    fechaAdquisicion: '12/02/2024',
    estado: EstadoEquipo.operativo,
    ubicacion: 'Oficina de TI',
    facultadId: 1,
    facultadNombre: 'Facultad de Ingeniería',
  ),
  Equipo(
    codigo: 'TI-PC-008',
    tipo: 'Computadora de escritorio',
    marca: 'HP',
    modelo: 'ProDesk 400',
    serie: 'SN-PC-2008',
    fechaAdquisicion: '18/04/2024',
    estado: EstadoEquipo.enReparacion,
    ubicacion: 'Taller de TI',
    facultadId: 1,
    facultadNombre: 'Facultad de Ingeniería',
    observaciones: 'Pendiente cambio de pasta térmica.',
    historial: [
      Mantenimiento(
        fecha: '28/03/2024',
        equipoCodigo: 'TI-PC-008',
        tecnicoNombre: 'Luis García',
        tipo: TipoMantenimiento.revision,
        descripcion:
            'Diagnóstico por reinicios aleatorios: sobrecalentamiento de CPU.',
        resultado: EstadoEquipo.enReparacion,
      ),
    ],
  ),
];

final List<Mantenimiento> mantenimientosMock = [
  for (final equipo in equiposMock) ...equipo.historial,
];

final List<Asignacion> asignacionesMock = [
  Asignacion(
    equipoCodigo: 'TI-LAP-001',
    responsableId: 5,
    responsableNombre: 'Juan Pérez',
    responsableUsername: 'jperez',
    responsableDetalle: 'Juan Pérez · @jperez',
    fechaEntrega: '01/02/2024',
    fechaPrevista: '31/12/2024',
  ),
  Asignacion(
    equipoCodigo: 'TI-PC-003',
    responsableId: 6,
    responsableNombre: 'María Torres',
    responsableUsername: 'mtorres',
    responsableDetalle: 'María Torres · @mtorres',
    fechaEntrega: '10/06/2023',
    fechaPrevista: '10/06/2024',
    fechaDevolucion: '15/01/2024',
  ),
  Asignacion(
    equipoCodigo: 'TI-PRO-006',
    responsableId: 7,
    responsableNombre: 'Carlos Ruiz',
    responsableUsername: 'cruz',
    responsableDetalle: 'Carlos Ruiz · @cruz',
    fechaEntrega: '05/03/2024',
    fechaPrevista: '20/12/2024',
  ),
  Asignacion(
    equipoCodigo: 'TI-MON-004',
    responsableNombre: 'Ana López',
    fechaEntrega: '12/09/2023',
    fechaPrevista: '12/09/2024',
    fechaDevolucion: '30/05/2024',
  ),
  Asignacion(
    equipoCodigo: 'TI-LAP-007',
    responsableId: 8,
    responsableNombre: 'Ana López',
    responsableUsername: 'alopez',
    responsableDetalle: 'Ana López · @alopez',
    fechaEntrega: '01/06/2024',
    fechaPrevista: '01/06/2025',
  ),
];

/// Estadísticas del panel según rol (espejo de /api/estadisticas/).
Map<String, int> estadisticas(bool esAdmin) {
  final equipos = equiposMock;
  final mantenimientos = esAdmin
      ? mantenimientosMock
      : mantenimientosMock
            .where((m) => m.tecnicoNombre == 'Luis García')
            .toList();
  return {
    'equipos': equipos.length,
    'operativos': equipos
        .where((e) => e.estado == EstadoEquipo.operativo)
        .length,
    'reparacion': equipos
        .where((e) => e.estado == EstadoEquipo.enReparacion)
        .length,
    'baja': equipos.where((e) => e.estado == EstadoEquipo.dadoDeBaja).length,
    'intervenciones': mantenimientos.length,
    'revisiones': mantenimientos
        .where((m) => m.tipo == TipoMantenimiento.revision)
        .length,
    'reparaciones': mantenimientos
        .where((m) => m.tipo == TipoMantenimiento.reparacion)
        .length,
    'disponibles': equipos
        .where(
          (e) => e.estado == EstadoEquipo.operativo && e.responsable == null,
        )
        .length,
    'asignadas': asignacionesMock.where((a) => a.activa).length,
    'devueltas': asignacionesMock.where((a) => !a.activa).length,
  };
}
