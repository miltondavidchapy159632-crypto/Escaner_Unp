import 'package:ticontrol_flutter/shared/models/models.dart';

enum AuthStatus { unknown, unauthenticated, authenticated }

class AuthState {
  const AuthState({
    required this.status,
    this.user,
    this.error,
    this.submitting = false,
  });

  const AuthState.unknown()
      : status = AuthStatus.unknown,
        user = null,
        error = null,
        submitting = false;

  const AuthState.unauthenticated({this.error, this.submitting = false})
      : status = AuthStatus.unauthenticated,
        user = null;

  const AuthState.authenticated(UsuarioApp usuario)
      : status = AuthStatus.authenticated,
        user = usuario,
        error = null,
        submitting = false;

  final AuthStatus status;
  final UsuarioApp? user;
  final String? error;
  final bool submitting;

  bool get autenticado => status == AuthStatus.authenticated;
  bool get esAdmin => user?.rol == RolUsuario.admin;

  AuthState conEnvio(bool enviando) => AuthState(
        status: status,
        user: user,
        error: null,
        submitting: enviando,
      );
}
