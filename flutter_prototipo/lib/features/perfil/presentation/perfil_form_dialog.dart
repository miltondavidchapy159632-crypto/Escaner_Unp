import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/features/auth/data/auth_repository.dart';
import 'package:ticontrol_flutter/features/perfil/data/perfil_repository.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';

class PerfilFormDialog extends ConsumerStatefulWidget {
  const PerfilFormDialog({super.key, required this.usuario});

  final UsuarioApp usuario;

  @override
  ConsumerState<PerfilFormDialog> createState() => _PerfilFormDialogState();
}

class _PerfilFormDialogState extends ConsumerState<PerfilFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nombresCtrl;
  late final TextEditingController _apellidosCtrl;
  late final TextEditingController _emailCtrl;
  bool _guardando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nombresCtrl = TextEditingController(text: widget.usuario.nombres);
    _apellidosCtrl = TextEditingController(text: widget.usuario.apellidos);
    _emailCtrl = TextEditingController(text: widget.usuario.email);
  }

  @override
  void dispose() {
    _nombresCtrl.dispose();
    _apellidosCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      final usuario = await ref
          .read(perfilRepositoryProvider)
          .actualizar(
            nombres: _nombresCtrl.text,
            apellidos: _apellidosCtrl.text,
            email: _emailCtrl.text,
          );
      if (mounted) Navigator.pop(context, usuario);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _error = mensajeDeError(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Editar perfil'),
      content: Form(
        key: _formKey,
        child: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nombresCtrl,
                  enabled: !_guardando,
                  decoration: const InputDecoration(labelText: 'Nombres'),
                  validator: (valor) => valor == null || valor.trim().isEmpty
                      ? 'Ingrese sus nombres.'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _apellidosCtrl,
                  enabled: !_guardando,
                  decoration: const InputDecoration(labelText: 'Apellidos'),
                  validator: (valor) => valor == null || valor.trim().isEmpty
                      ? 'Ingrese sus apellidos.'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _emailCtrl,
                  enabled: !_guardando,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Correo'),
                  validator: (valor) {
                    final correo = valor?.trim() ?? '';
                    return correo.contains('@')
                        ? null
                        : 'Ingrese un correo válido.';
                  },
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: const TextStyle(color: ctPeligro, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _guardando ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _guardando ? null : _guardar,
          child: Text(_guardando ? 'Guardando…' : 'Guardar cambios'),
        ),
      ],
    );
  }
}

class PasswordFormDialog extends ConsumerStatefulWidget {
  const PasswordFormDialog({super.key});

  @override
  ConsumerState<PasswordFormDialog> createState() => _PasswordFormDialogState();
}

class _PasswordFormDialogState extends ConsumerState<PasswordFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _actualCtrl = TextEditingController();
  final _nuevaCtrl = TextEditingController();
  final _confirmacionCtrl = TextEditingController();
  bool _guardando = false;
  String? _error;

  @override
  void dispose() {
    _actualCtrl.dispose();
    _nuevaCtrl.dispose();
    _confirmacionCtrl.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    if (_nuevaCtrl.text != _confirmacionCtrl.text) {
      setState(
        () => _error = 'La nueva contraseña y su confirmación no coinciden.',
      );
      return;
    }
    if (_actualCtrl.text == _nuevaCtrl.text) {
      setState(
        () => _error = 'La nueva contraseña debe ser diferente a la actual.',
      );
      return;
    }
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      await ref
          .read(perfilRepositoryProvider)
          .cambiarPassword(
            actual: _actualCtrl.text,
            nueva: _nuevaCtrl.text,
            confirmacion: _confirmacionCtrl.text,
          );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _guardando = false;
        _error = mensajeDeError(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Cambiar contraseña'),
      content: Form(
        key: _formKey,
        child: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _actualCtrl,
                  enabled: !_guardando,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Contraseña actual',
                  ),
                  validator: (valor) => valor == null || valor.isEmpty
                      ? 'Ingrese la contraseña actual.'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _nuevaCtrl,
                  enabled: !_guardando,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Nueva contraseña',
                  ),
                  validator: (valor) => valor == null || valor.isEmpty
                      ? 'Ingrese la nueva contraseña.'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _confirmacionCtrl,
                  enabled: !_guardando,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Confirmar nueva contraseña',
                  ),
                  validator: (valor) => valor == null || valor.isEmpty
                      ? 'Confirme la nueva contraseña.'
                      : null,
                ),
                const SizedBox(height: 10),
                const Text(
                  'Al cambiarla se revocarán los tokens anteriores y deberás iniciar sesión nuevamente.',
                  style: TextStyle(color: ctTextoMudo, fontSize: 11.5),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: const TextStyle(color: ctPeligro, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _guardando ? null : () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _guardando ? null : _guardar,
          child: Text(_guardando ? 'Actualizando…' : 'Cambiar contraseña'),
        ),
      ],
    );
  }
}
