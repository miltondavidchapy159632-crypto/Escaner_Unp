import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../theme.dart';

/// Pantalla de solicitudes de soporte y seguimiento por rol.
class SolicitudesScreen extends StatelessWidget {
  const SolicitudesScreen({
    super.key,
    required this.usuario,
    required this.solicitudes,
  });

  final UsuarioApp usuario;
  final List<SolicitudMantenimiento> solicitudes;

  @override
  Widget build(BuildContext context) {
    final visibles = usuario.rol == RolUsuario.solicitante
        ? solicitudes.where((s) => s.solicitante == usuario.username).toList()
        : solicitudes;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          usuario.rol == RolUsuario.solicitante
              ? 'Mis solicitudes de soporte'
              : 'Bandeja de solicitudes',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        if (visibles.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text('No hay solicitudes registradas.'),
            ),
          )
        else
          ...visibles.map(
            (s) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                leading:
                    const Icon(Icons.support_agent_rounded, color: ctTurquesa),
                title: Text(
                    '#${s.id} · ${s.equipoCodigo} (${s.prioridad.etiqueta})'),
                subtitle: Text(
                    '${s.descripcion}\nEstado: ${s.estado.etiqueta} · Técnico: ${s.tecnicoAsignado ?? "Sin asignar"}'),
                isThreeLine: true,
              ),
            ),
          ),
      ],
    );
  }
}
