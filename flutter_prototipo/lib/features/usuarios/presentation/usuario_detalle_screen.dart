import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/features/auth/data/auth_repository.dart';
import 'package:ticontrol_flutter/features/usuarios/data/usuarios_repository.dart';
import 'package:ticontrol_flutter/features/usuarios/presentation/usuario_form_screen.dart';
import 'package:ticontrol_flutter/shared/widgets/widgets.dart';

class UsuarioDetalleScreen extends ConsumerWidget {
  const UsuarioDetalleScreen({super.key, required this.username});

  final String username;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(usuarioDetalleProvider(username));
    final esAdmin = ref.watch(authControllerProvider).user?.esAdmin == true;
    return Scaffold(
      appBar: AppBar(
        title: Text('@$username'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
        actions: [
          if (esAdmin && async.valueOrNull != null)
            IconButton(
              tooltip: 'Editar usuario',
              icon: const Icon(Icons.edit_outlined, color: ctTextoSuave),
              onPressed: () async {
                final guardado = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) => UsuarioFormScreen(usuario: async.value),
                  ),
                );
                if (guardado == true) {
                  ref.invalidate(usuarioDetalleProvider(username));
                  ref.invalidate(usuariosProvider);
                }
              },
            ),
        ],
      ),
      body: async.when(
        loading: () => const CargandoVista(),
        error: (error, _) => ErrorVista(
          mensaje: mensajeDeError(error),
          onReintentar: () => ref.invalidate(usuarioDetalleProvider(username)),
        ),
        data: (usuario) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    Avatar(iniciales: usuario.iniciales, radio: 28),
                    const SizedBox(height: 12),
                    Text(
                      usuario.nombre,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '@${usuario.username}',
                      style: const TextStyle(color: ctTextoMudo),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      children: [
                        Pill(texto: usuario.rolLabel, color: ctTurquesa),
                        Pill(
                          texto: usuario.activo
                              ? 'Cuenta activa'
                              : 'Cuenta inactiva',
                          color: usuario.activo ? ctExito : ctTextoMudo,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _dato('Nombres', usuario.nombres),
                    _dato('Apellidos', usuario.apellidos),
                    _dato('Correo', usuario.email),
                    _dato('Registro', usuario.fechaRegistro),
                    _dato('Último acceso', usuario.ultimoAcceso ?? '—'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Facultades',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    if (usuario.facultades.isEmpty)
                      const Text(
                        'Sin facultades asociadas.',
                        style: TextStyle(color: ctTextoMudo, fontSize: 12),
                      )
                    else
                      for (final facultad in usuario.facultades)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.account_balance_outlined,
                                size: 17,
                                color: ctTurquesa,
                              ),
                              const SizedBox(width: 8),
                              Expanded(child: Text(facultad.nombre)),
                              if (!facultad.activo)
                                const Pill(
                                  texto: 'Inactiva',
                                  color: ctTextoMudo,
                                ),
                            ],
                          ),
                        ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dato(String etiqueta, String valor) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      children: [
        SizedBox(
          width: 120,
          child: Text(
            etiqueta,
            style: const TextStyle(color: ctTextoMudo, fontSize: 12),
          ),
        ),
        Expanded(
          child: Text(
            valor.isEmpty ? '—' : valor,
            style: const TextStyle(fontSize: 12.5),
          ),
        ),
      ],
    ),
  );
}
