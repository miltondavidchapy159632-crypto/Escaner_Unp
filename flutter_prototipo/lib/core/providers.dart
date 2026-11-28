import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticontrol_flutter/core/config/env.dart';
import 'package:ticontrol_flutter/core/network/api_client.dart';
import 'package:ticontrol_flutter/core/storage/token_storage.dart';
import 'package:ticontrol_flutter/features/auth/data/auth_repository.dart';
import 'package:ticontrol_flutter/features/auth/domain/auth_gateway.dart';
import 'package:ticontrol_flutter/features/auth/presentation/auth_controller.dart';
import 'package:ticontrol_flutter/features/auth/domain/auth_state.dart';

/// Punto de composición de infraestructura y autenticación.
final tokenStorageProvider = Provider<TokenStorage>((ref) {
  return SecureTokenStorage();
});

final apiClientProvider = Provider<ApiClient>((ref) {
  final client = ApiClient(
    baseUrl: Env.apiBaseUrl,
    tokenStorage: ref.watch(tokenStorageProvider),
  );
  ref.onDispose(client.close);
  return client;
});

final authGatewayProvider = Provider<AuthGateway>((ref) {
  return AuthRepository(
    api: ref.watch(apiClientProvider),
    storage: ref.watch(tokenStorageProvider),
  );
});

final authControllerProvider =
    NotifierProvider<AuthController, AuthState>(AuthController.new);
