import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/features/usuarios/data/usuarios_repository.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';
import 'package:ticontrol_flutter/shared/widgets/widgets.dart';

/// Gestión de usuarios (solo admin): cuentas, roles, estado y facultades.
class UsuariosScreen extends ConsumerWidget {
  const UsuariosScreen({super.key});

  Future<void> _refrescar(WidgetRef ref) async {
    ref.invalidate(usuariosProvider);
    ref.invalidate(solicitantesActivosProvider);
    await ref.read(usuariosProvider.future);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usuariosAsync = ref.watch(usuariosProvider);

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
                '${usuariosAsync.valueOrNull?.length ?? 0} usuarios',
                style: const TextStyle(color: ctTextoMudo, fontSize: 12),
              ),
            ],
          ),
        ),
        Expanded(
          child: usuariosAsync.when(
            loading: () => const CargandoVista(),
            error: (error, _) => ErrorVista(
              mensaje: error.toString(),
              onReintentar: () => _refrescar(ref),
            ),
            data: (usuarios) {
              if (usuarios.isEmpty) {
                return RefreshIndicator(
                  color: ctTurquesa,
                  onRefresh: () => _refrescar(ref),
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: const [
                      SizedBox(height: 80),
                      VacioVista(
                        mensaje: 'No hay usuarios registrados',
                        icono: Icons.group_outlined,
                      ),
                    ],
                  ),
                );
              }

              return RefreshIndicator(
                color: ctTurquesa,
                onRefresh: () => _refrescar(ref),
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                  itemCount: usuarios.length,
                  itemBuilder: (context, i) => _tarjeta(usuarios[i]),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _tarjeta(UsuarioApp usuario) {
    final facultad = usuario.facultadNombre.isNotEmpty
        ? usuario.facultadNombre
        : (usuario.facultades.isNotEmpty
              ? usuario.facultades.map((f) => f.nombre).join(', ')
              : 'Sin facultad');

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: Avatar(iniciales: usuario.iniciales),
        title: Text(
          usuario.nombre,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '@${usuario.username} · $facultad',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: ctTextoMudo, fontSize: 11.5),
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Pill(
              texto: usuario.rol.etiqueta,
              color: usuario.rol == RolUsuario.admin ? ctTurquesa : ctInfo,
            ),
            const SizedBox(height: 4),
            Pill(
              texto: usuario.activo ? 'Activa' : 'Inactiva',
              color: usuario.activo ? ctExito : const Color(0xFF94A3B8),
            ),
          ],
        ),
      ),
    );
  }
}
