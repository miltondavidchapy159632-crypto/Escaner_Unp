import 'package:ticontrol_flutter/shared/models/models.dart';

class FichaEquipo {
  const FichaEquipo({
    required this.equipo,
    required this.historial,
    this.asignacionActiva,
  });

  final Equipo equipo;
  final Asignacion? asignacionActiva;
  final List<Mantenimiento> historial;
}
