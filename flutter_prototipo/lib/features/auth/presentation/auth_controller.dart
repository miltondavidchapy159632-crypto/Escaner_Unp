import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/features/auth/data/auth_repository.dart';
import 'package:ticontrol_flutter/features/auth/domain/auth_state.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';

class AuthController extends Notifier<AuthState> {
  bool _descartado = false;

  @override
  AuthState build() {
    ref.onDispose(() => _descartado = true);

    final gateway = ref.watch(authGatewayProvider);
    gateway.setSessionExpiredHandler(_sesionExpirada);
    Future<void>.microtask(_restaurarSesion);

    return const AuthState.unknown();
  }

  Future<void> _restaurarSesion() async {
    try {
      final usuario = await ref.read(authGatewayProvider).restore();
      if (_descartado) return;
      state = usuario == null
          ? const AuthState.unauthenticated()
          : AuthState.authenticated(usuario);
    } catch (error) {
      if (_descartado) return;
      state = AuthState.unauthenticated(
        error: 'No se pudo recuperar la sesión: ${mensajeDeError(error)}',
      );
    }
  }

  Future<void> ingresar({
    required String usuario,
    required String clave,
  }) async {
    if (state.submitting) return;

    state = state.conEnvio(true);
    try {
      final user = await ref
          .read(authGatewayProvider)
          .login(username: usuario.trim(), password: clave);
      if (_descartado) return;
      state = AuthState.authenticated(user);
    } catch (error) {
      if (_descartado) return;
      state = AuthState.unauthenticated(error: mensajeDeError(error));
    }
  }

  void actualizarUsuario(UsuarioApp usuario) {
    if (_descartado || state.status != AuthStatus.authenticated) return;
    state = AuthState.authenticated(usuario);
  }

  Future<void> cerrarSesion() async {
    try {
      await ref.read(authGatewayProvider).logout();
    } finally {
      if (!_descartado) {
        state = const AuthState.unauthenticated();
      }
    }
  }

  void _sesionExpirada() {
    if (_descartado) return;
    state = const AuthState.unauthenticated(
      error: 'Tu sesión expiró. Vuelve a iniciar sesión.',
    );
  }
}
