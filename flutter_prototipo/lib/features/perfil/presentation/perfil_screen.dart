import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/config/server_config.dart';
import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/features/auth/data/auth_repository.dart';
import 'package:ticontrol_flutter/features/perfil/data/perfil_repository.dart';
import 'package:ticontrol_flutter/features/perfil/presentation/perfil_form_dialog.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';
import 'package:ticontrol_flutter/shared/widgets/server_config_dialog.dart';
import 'package:ticontrol_flutter/shared/widgets/widgets.dart';

class PerfilScreen extends ConsumerStatefulWidget {
  const PerfilScreen({super.key});

  @override
  ConsumerState<PerfilScreen> createState() => _PerfilScreenState();
}

class _PerfilScreenState extends ConsumerState<PerfilScreen> {
  bool _dialogoAbierto = false;

  Future<void> _refrescar() async {
    ref.invalidate(perfilProvider);
    await ref.read(perfilProvider.future);
  }

  Future<void> _editar(UsuarioApp usuario) async {
    setState(() => _dialogoAbierto = true);
    final actualizado = await showDialog<UsuarioApp>(
      context: context,
      builder: (_) => PerfilFormDialog(usuario: usuario),
    );
    if (!mounted) return;
    setState(() => _dialogoAbierto = false);
    if (actualizado != null) {
      ref.read(authControllerProvider.notifier).actualizarUsuario(actualizado);
      await _refrescar();
    }
  }

  Future<void> _cambiarPassword() async {
    setState(() => _dialogoAbierto = true);
    final cambiada = await showDialog<bool>(
      context: context,
      builder: (_) => const PasswordFormDialog(),
    );
    if (!mounted) return;
    setState(() => _dialogoAbierto = false);
    if (cambiada != true) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Contraseña actualizada'),
        content: const Text(
          'Los tokens anteriores quedaron revocados. Vuelve a iniciar sesión con la nueva contraseña.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    await ref.read(authControllerProvider.notifier).cerrarSesion();
  }

  Future<void> _configurarServidor() async {
    setState(() => _dialogoAbierto = true);
    await showServerConfigDialog(context);
    if (!mounted) return;
    setState(() => _dialogoAbierto = false);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(perfilProvider);
    final config = ref.watch(serverConfigProvider);
    return AutoRefresh(
      enabled: !_dialogoAbierto,
      onRefresh: _refrescar,
      child: async.when(
        loading: () => const CargandoVista(),
        error: (error, _) => ErrorVista(
          mensaje: mensajeDeError(error),
          onReintentar: _refrescar,
        ),
        data: (perfil) => RefreshIndicator(
          color: ctTurquesa,
          onRefresh: _refrescar,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Avatar(
                            iniciales: perfil.usuario.iniciales,
                            radio: 28,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  perfil.usuario.nombre,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  '@${perfil.usuario.username}',
                                  style: const TextStyle(color: ctTextoMudo),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Editar perfil',
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () => _editar(perfil.usuario),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          Pill(
                            texto: perfil.usuario.rolLabel,
                            color: ctTurquesa,
                          ),
                          if (perfil.usuario.facultadNombre.isNotEmpty)
                            Pill(
                              texto: perfil.usuario.facultadNombre,
                              color: ctInfo,
                            ),
                          for (final facultad in perfil.usuario.facultades)
                            if (facultad.id != perfil.usuario.facultadId)
                              Pill(texto: facultad.nombre, color: ctInfo),
                        ],
                      ),
                      const SizedBox(height: 14),
                      OutlinedButton.icon(
                        onPressed: _cambiarPassword,
                        icon: const Icon(Icons.lock_outline_rounded, size: 18),
                        label: const Text('Cambiar contraseña'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.dns_outlined, color: ctTurquesa),
                  title: const Text('Servidor de la API'),
                  subtitle: Text(visibleServer(config.baseUrl)),
                  trailing: TextButton(
                    onPressed: _configurarServidor,
                    child: const Text('Cambiar'),
                  ),
                ),
              ),
              if (perfil.tarjetas.isNotEmpty) ...[
                const SizedBox(height: 14),
                GridView.count(
                  crossAxisCount: MediaQuery.of(context).size.width >= 900
                      ? 4
                      : 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: MediaQuery.of(context).size.width >= 900
                      ? 2.1
                      : 1.8,
                  children: [
                    for (var i = 0; i < perfil.tarjetas.length; i++)
                      KpiCard(
                        icono: _iconoPerfil(perfil.tarjetas[i].clave),
                        valor: perfil.tarjetas[i].valor,
                        etiqueta: perfil.tarjetas[i].etiqueta,
                        color: _colorPerfil(i),
                      ),
                  ],
                ),
              ],
              if (perfil.equipos.isNotEmpty) ...[
                const _TituloSeccion('Equipos a mi cargo'),
                for (final equipo in perfil.equipos)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: const Icon(
                        Icons.laptop_rounded,
                        color: ctTurquesa,
                      ),
                      title: Text(equipo.equipoCodigo),
                      subtitle: Text(equipo.equipoDescripcion),
                      trailing: PillAsignacion(activa: equipo.activa),
                      onTap: () => context.push(
                        '/equipo/${Uri.encodeComponent(equipo.equipoCodigo)}',
                      ),
                    ),
                  ),
              ],
              if (perfil.solicitudes.isNotEmpty) ...[
                const _TituloSeccion('Mis solicitudes'),
                for (final solicitud in perfil.solicitudes)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: const Icon(
                        Icons.support_agent_rounded,
                        color: ctAviso,
                      ),
                      title: Text(
                        solicitud.descripcion,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${solicitud.equipoCodigo} · ${solicitud.estado.etiqueta}',
                      ),
                      onTap: () => context.push('/solicitud/${solicitud.id}'),
                    ),
                  ),
              ],
              if (perfil.solicitudesAsignadas.isNotEmpty) ...[
                const _TituloSeccion('Solicitudes asignadas'),
                for (final solicitud in perfil.solicitudesAsignadas)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: const Icon(
                        Icons.assignment_rounded,
                        color: ctInfo,
                      ),
                      title: Text(
                        solicitud.descripcion,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${solicitud.equipoCodigo} · ${solicitud.estado.etiqueta}',
                      ),
                      onTap: () => context.push('/solicitud/${solicitud.id}'),
                    ),
                  ),
              ],
              if (perfil.intervenciones.isNotEmpty) ...[
                const _TituloSeccion('Intervenciones recientes'),
                for (final intervencion in perfil.intervenciones)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: const Icon(
                        Icons.build_rounded,
                        color: ctTurquesa,
                      ),
                      title: Text(
                        '${intervencion.tipo.etiqueta} · ${intervencion.equipoCodigo}',
                      ),
                      subtitle: Text(
                        intervencion.descripcion,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () =>
                          context.push('/mantenimiento/${intervencion.id}'),
                    ),
                  ),
              ],
              if (perfil.actividad.isNotEmpty) ...[
                const _TituloSeccion('Actividad reciente'),
                for (final evento in perfil.actividad)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: Icon(
                        evento.tipo == 'mantenimiento'
                            ? Icons.build_rounded
                            : Icons.swap_horiz_rounded,
                        color: ctTextoSuave,
                      ),
                      title: Text(evento.titulo),
                      subtitle: Text('${evento.fecha} · ${evento.detalle}'),
                      trailing: Text(
                        evento.resultado,
                        style: const TextStyle(
                          color: ctTextoMudo,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  IconData _iconoPerfil(String clave) {
    if (clave.contains('solicitud')) return Icons.support_agent_rounded;
    if (clave.contains('intervencion') || clave.contains('mantenimiento')) {
      return Icons.build_rounded;
    }
    if (clave.contains('equipo') || clave.contains('asignacion')) {
      return Icons.laptop_rounded;
    }
    return Icons.insights_rounded;
  }

  Color _colorPerfil(int indice) => switch (indice % 4) {
    0 => ctTurquesa,
    1 => ctAviso,
    2 => ctInfo,
    _ => ctExito,
  };
}

class _TituloSeccion extends StatelessWidget {
  const _TituloSeccion(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 16, 0, 8),
    child: Text(
      texto,
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
    ),
  );
}
