import '../models/models.dart';

/// Datos de demostración del prototipo (espejo del seed_demo web).
/// Son listas mutables para que las pantallas del prototipo puedan
/// registrar intervenciones y usuarios en memoria durante la demo.
final List<UsuarioApp> usuariosMock = [
  UsuarioApp(
      username: 'admin', nombre: 'Administrador TI', rol: RolUsuario.admin),
  UsuarioApp(
      username: 'tecnico', nombre: 'Luis García', rol: RolUsuario.tecnico),
  UsuarioApp(
      username: 'psanchez', nombre: 'Pedro Sánchez', rol: RolUsuario.tecnico),
  UsuarioApp(username: 'rdiaz', nombre: 'Rosa Díaz', rol: RolUsuario.tecnico),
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
    responsable: 'Juan Pérez · Docente (Matemáticas)',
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
    historial: [
      Mantenimiento(
        fecha: '22/05/2024',
        equipoCodigo: 'TI-PC-003',
        tecnicoNombre: 'Pedro Sánchez',
        tipo: TipoMantenimiento.revision,
        descripcion:
            'Revisión preventiva: limpieza interna y verificación de antivirus.',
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
    ubicacion: 'Área de TI',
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
    responsable: 'Juan Pérez',
    fechaEntrega: '01/02/2024',
    fechaPrevista: '31/12/2024',
  ),
  Asignacion(
    equipoCodigo: 'TI-PC-003',
    responsable: 'María Torres',
    fechaEntrega: '10/06/2023',
    fechaPrevista: '10/06/2024',
    fechaDevolucion: '15/01/2024',
  ),
  Asignacion(
    equipoCodigo: 'TI-PRO-006',
    responsable: 'Carlos Ruiz',
    fechaEntrega: '05/03/2024',
    fechaPrevista: '20/12/2024',
  ),
  Asignacion(
    equipoCodigo: 'TI-MON-004',
    responsable: 'Ana López',
    fechaEntrega: '12/09/2023',
    fechaPrevista: '12/09/2024',
    fechaDevolucion: '30/05/2024',
  ),
  Asignacion(
    equipoCodigo: 'TI-LAP-007',
    responsable: 'Luis García',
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
    'operativos':
        equipos.where((e) => e.estado == EstadoEquipo.operativo).length,
    'reparacion':
        equipos.where((e) => e.estado == EstadoEquipo.enReparacion).length,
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
            (e) => e.estado == EstadoEquipo.operativo && e.responsable == null)
        .length,
    'asignadas': asignacionesMock.where((a) => a.activa).length,
    'devueltas': asignacionesMock.where((a) => !a.activa).length,
  };
}
