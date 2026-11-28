import 'package:ticontrol_flutter/shared/models/models.dart';

/// Contrato de autenticación para permitir dobles de prueba.
abstract interface class AuthGateway {
  void setSessionExpiredHandler(void Function()? handler);

  Future<UsuarioApp> login({
    required String username,
    required String password,
  });

  /// Devuelve el usuario si hay una sesión persistida válida.
  Future<UsuarioApp?> restore();

  Future<void> logout();
}
