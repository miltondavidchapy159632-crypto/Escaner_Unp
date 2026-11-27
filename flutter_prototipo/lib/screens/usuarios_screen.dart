import 'package:material_ui/material_ui.dart';

import '../data/mock_data.dart';
import '../models/models.dart';
import '../theme.dart';
import '../widgets/widgets.dart';

/// Gestión de usuarios (solo admin): lista + alta en memoria.
class UsuariosScreen extends StatefulWidget {
  const UsuariosScreen({super.key});

  @override
  State<UsuariosScreen> createState() => _UsuariosScreenState();
}

class _UsuariosScreenState extends State<UsuariosScreen> {
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
          child: Row(
            children: [
              const Text(
                'Cuentas del sistema',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const Spacer(),
              Text(
                '${usuariosMock.length} usuarios',
                style: const TextStyle(color: ctTextoMudo, fontSize: 12),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 84),
            itemCount: usuariosMock.length,
            itemBuilder: (context, i) {
              final u = usuariosMock[i];
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: Avatar(iniciales: u.iniciales),
                  title: Text(
                    u.nombre,
                    style: const TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text('@${u.username}',
                      style:
                          const TextStyle(color: ctTextoMudo, fontSize: 11.5)),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Pill(
                        texto: u.rol.etiqueta,
                        color: u.rol == RolUsuario.admin ? ctTurquesa : ctInfo,
                      ),
                      const SizedBox(height: 4),
                      Pill(
                        texto: u.activo ? 'Activa' : 'Inactiva',
                        color: u.activo ? ctExito : const Color(0xFF94A3B8),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
