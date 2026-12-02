import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/network/api_exception.dart';
import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/features/auth/data/auth_repository.dart';
import 'package:ticontrol_flutter/features/catalogos/data/catalogos_repository.dart';
import 'package:ticontrol_flutter/features/usuarios/data/usuarios_repository.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';
import 'package:ticontrol_flutter/shared/widgets/widgets.dart';

class UsuarioFormScreen extends ConsumerStatefulWidget {
  const UsuarioFormScreen({super.key, this.usuario});

  final UsuarioApp? usuario;

  @override
  ConsumerState<UsuarioFormScreen> createState() => _UsuarioFormScreenState();
}

class _UsuarioFormScreenState extends ConsumerState<UsuarioFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _nombresCtrl = TextEditingController();
  final _apellidosCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();

  late RolUsuario _rol;
  int? _facultadId;
  Set<int> _facultadesIds = {};
  bool _activo = true;
  bool _guardando = false;
  String? _error;
  bool get _editando => widget.usuario != null;

  @override
  void initState() {
    super.initState();
    final usuario = widget.usuario;
    _rol = usuario?.rol ?? RolUsuario.solicitante;
    if (usuario != null) {
      _usernameCtrl.text = usuario.username;
      _nombresCtrl.text = usuario.nombres;
      _apellidosCtrl.text = usuario.apellidos;
      _emailCtrl.text = usuario.email;
      _activo = usuario.activo;
      _facultadId = usuario.facultadId;
      _facultadesIds = usuario.facultadesIds.toSet();
    }
  }

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    _nombresCtrl.dispose();
    _apellidosCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    if (_rol == RolUsuario.solicitante && _facultadId == null) {
      setState(
        () => _error = 'Seleccione la facultad directa del solicitante.',
      );
      return;
    }
    if (_rol == RolUsuario.tecnico && _facultadesIds.isEmpty) {
      setState(() => _error = 'Seleccione al menos una facultad de cobertura.');
      return;
    }
    setState(() {
      _guardando = true;
      _error = null;
    });
    final repository = ref.read(usuariosRepositoryProvider);
    try {
      final UsuarioApp usuario;
      if (_editando) {
        usuario = await repository.actualizar(
          widget.usuario!.username,
          password: _passwordCtrl.text,
          nombres: _nombresCtrl.text,
          apellidos: _apellidosCtrl.text,
          email: _emailCtrl.text,
          rol: _rol,
          activo: _activo,
          facultadId: _facultadId,
          facultadesIds: _facultadesIds.toList(),
        );
      } else {
        usuario = await repository.crear(
          username: _usernameCtrl.text,
          password: _passwordCtrl.text,
          nombres: _nombresCtrl.text,
          apellidos: _apellidosCtrl.text,
          email: _emailCtrl.text,
          rol: _rol,
          activo: _activo,
          facultadId: _facultadId,
          facultadesIds: _facultadesIds.toList(),
        );
      }
      if (!mounted) return;
      ref.invalidate(usuarioDetalleProvider(usuario.username));
      ref.invalidate(usuariosProvider);
      ref.invalidate(solicitantesProvider);
      ref.invalidate(solicitantesActivosProvider);
      ref.invalidate(tecnicosProvider);
      context.pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _error = mensajeDeError(error);
      });
      if (error is ApiException && error.statusCode == 409 && _editando) {
        await _refrescarDetalle();
      }
    }
  }

  Future<void> _refrescarDetalle() async {
    final username = widget.usuario?.username;
    if (username == null) return;
    ref.invalidate(usuarioDetalleProvider(username));
    try {
      await ref.read(usuarioDetalleProvider(username).future);
    } catch (_) {}
  }

  void _cambiarRol(RolUsuario? rol) {
    if (rol == null) return;
    setState(() {
      _rol = rol;
      _facultadId = null;
      _facultadesIds = {};
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_editando ? 'Editar usuario' : 'Nuevo usuario'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    TextFormField(
                      controller: _usernameCtrl,
                      enabled: !_editando && !_guardando,
                      decoration: const InputDecoration(labelText: 'Usuario'),
                      validator: (valor) =>
                          valor == null || valor.trim().isEmpty
                          ? 'Ingrese un nombre de usuario.'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _nombresCtrl,
                      decoration: const InputDecoration(labelText: 'Nombres'),
                      validator: (valor) =>
                          valor == null || valor.trim().isEmpty
                          ? 'Ingrese los nombres.'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _apellidosCtrl,
                      decoration: const InputDecoration(labelText: 'Apellidos'),
                      validator: (valor) =>
                          valor == null || valor.trim().isEmpty
                          ? 'Ingrese los apellidos.'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(labelText: 'Correo'),
                      validator: (valor) {
                        final correo = valor?.trim() ?? '';
                        if (correo.isEmpty || !correo.contains('@')) {
                          return 'Ingrese un correo válido.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _passwordCtrl,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: _editando
                            ? 'Nueva contraseña (opcional)'
                            : 'Contraseña',
                        helperText: _editando
                            ? 'Déjela vacía para conservarla.'
                            : null,
                      ),
                      validator: (valor) {
                        if (!_editando && (valor == null || valor.isEmpty)) {
                          return 'Ingrese una contraseña.';
                        }
                        return null;
                      },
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
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DropdownButtonFormField<RolUsuario>(
                      initialValue: _rol,
                      decoration: const InputDecoration(labelText: 'Rol'),
                      items: [
                        for (final rol in RolUsuario.values)
                          DropdownMenuItem(
                            value: rol,
                            child: Text(rol.etiqueta),
                          ),
                      ],
                      onChanged: _guardando ? null : _cambiarRol,
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Cuenta activa'),
                      subtitle: const Text(
                        'Los usuarios inactivos no pueden iniciar sesión.',
                      ),
                      value: _activo,
                      onChanged: _guardando
                          ? null
                          : (valor) => setState(() => _activo = valor),
                    ),
                    if (_rol == RolUsuario.solicitante) ...[
                      const SizedBox(height: 8),
                      ref
                          .watch(facultadesActivasProvider)
                          .when(
                            loading: () => const LinearProgressIndicator(),
                            error: (error, _) =>
                                ErrorVista(mensaje: mensajeDeError(error)),
                            data: (facultades) => DropdownButtonFormField<int>(
                              key: ValueKey(_facultadId),
                              initialValue:
                                  facultades.any((f) => f.id == _facultadId)
                                  ? _facultadId
                                  : null,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Facultad directa',
                              ),
                              items: [
                                for (final facultad in facultades)
                                  DropdownMenuItem(
                                    value: facultad.id,
                                    child: Text(
                                      facultad.nombre,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                              onChanged: _guardando
                                  ? null
                                  : (id) => setState(() => _facultadId = id),
                            ),
                          ),
                    ],
                    if (_rol == RolUsuario.tecnico)
                      ref
                          .watch(facultadesActivasProvider)
                          .when(
                            loading: () => const LinearProgressIndicator(),
                            error: (error, _) =>
                                ErrorVista(mensaje: mensajeDeError(error)),
                            data: (facultades) => Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Facultades de cobertura',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 8,
                                  children: [
                                    for (final facultad in facultades)
                                      FilterChip(
                                        label: Text(facultad.nombre),
                                        selected: _facultadesIds.contains(
                                          facultad.id,
                                        ),
                                        onSelected: _guardando
                                            ? null
                                            : (seleccionada) => setState(() {
                                                if (seleccionada) {
                                                  _facultadesIds.add(
                                                    facultad.id,
                                                  );
                                                } else {
                                                  _facultadesIds.remove(
                                                    facultad.id,
                                                  );
                                                }
                                              }),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                  ],
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              Text(
                _error!,
                style: const TextStyle(color: ctPeligro, fontSize: 12.5),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            onPressed: _guardando ? null : _guardar,
            child: Text(_guardando ? 'Guardando…' : 'Guardar usuario'),
          ),
        ),
      ),
    );
  }
}
