class DashboardStats {
  const DashboardStats({
    this.alcance = '',
    this.equipos = 0,
    this.operativos = 0,
    this.reparacion = 0,
    this.baja = 0,
    this.porcentajeOperativo = 0,
    this.porTipo = const {},
    this.disponibles = 0,
    this.asignacionesActivas = 0,
    this.equiposAsignados = 0,
    this.devueltas = 0,
    this.asignacionesVencidas = 0,
    this.asignacionesPorVencer = 0,
    this.tasaDevolucion = 0,
    this.intervenciones = 0,
    this.revisiones = 0,
    this.reparaciones = 0,
    this.mantenimientosOperativos = 0,
    this.solicitudesPendientes = 0,
    this.solicitudesTotal = 0,
    this.solicitudesEnProceso = 0,
    this.solicitudesResueltas = 0,
    this.usuariosActivos = 0,
    this.usuariosTotal = 0,
    this.tecnicosActivos = 0,
  });

  final String alcance;
  final int equipos;
  final int operativos;
  final int reparacion;
  final int baja;
  final int porcentajeOperativo;
  final Map<String, int> porTipo;
  final int disponibles;
  final int asignacionesActivas;
  final int equiposAsignados;
  final int devueltas;
  final int asignacionesVencidas;
  final int asignacionesPorVencer;
  final int tasaDevolucion;
  final int intervenciones;
  final int revisiones;
  final int reparaciones;
  final int mantenimientosOperativos;
  final int solicitudesPendientes;
  final int solicitudesTotal;
  final int solicitudesEnProceso;
  final int solicitudesResueltas;
  final int usuariosActivos;
  final int usuariosTotal;
  final int tecnicosActivos;
}

class EstadisticaFacultad {
  const EstadisticaFacultad({
    required this.id,
    required this.codigo,
    required this.nombre,
    required this.activa,
    this.total = 0,
    this.operativos = 0,
    this.enMantenimiento = 0,
    this.dadosDeBaja = 0,
    this.disponibles = 0,
  });

  final int? id;
  final String? codigo;
  final String nombre;
  final bool activa;
  final int total;
  final int operativos;
  final int enMantenimiento;
  final int dadosDeBaja;
  final int disponibles;

  factory EstadisticaFacultad.fromJson(Map<String, dynamic> json) {
    return EstadisticaFacultad(
      id: json['facultadId'] is int ? json['facultadId'] as int : null,
      codigo: json['facultadCodigo']?.toString(),
      nombre: json['facultadNombre']?.toString() ?? 'Sin facultad',
      activa: json['activo'] == true,
      total: _entero(json['total']),
      operativos: _entero(json['operativos']),
      enMantenimiento: _entero(json['enMantenimiento']),
      dadosDeBaja: _entero(json['dadosDeBaja']),
      disponibles: _entero(json['disponibles']),
    );
  }

  static int _entero(Object? value) =>
      value is int ? value : int.tryParse('$value') ?? 0;
}
