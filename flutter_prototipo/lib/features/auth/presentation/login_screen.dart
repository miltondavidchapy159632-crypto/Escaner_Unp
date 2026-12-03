import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/config/server_config.dart';
import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/core/theme/theme.dart';
import 'package:ticontrol_flutter/shared/widgets/server_config_dialog.dart';
import 'package:ticontrol_flutter/shared/widgets/widgets.dart';

/// Pantalla de acceso: tarjeta centrada sobre fondo oscuro con resplandores.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _usuarioCtrl = TextEditingController();
  final _claveCtrl = TextEditingController();
  bool _ocultarClave = true;

  @override
  void dispose() {
    _usuarioCtrl.dispose();
    _claveCtrl.dispose();
    super.dispose();
  }

  void _ingresar() {
    final auth = ref.read(authControllerProvider);
    if (auth.submitting) return;

    ref
        .read(authControllerProvider.notifier)
        .ingresar(usuario: _usuarioCtrl.text, clave: _claveCtrl.text);
  }

  Future<void> _configurarServidor() async {
    await showServerConfigDialog(context);
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final config = ref.watch(serverConfigProvider);

    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            // Fondo con resplandores turquesa/esmeralda.
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(-0.8, -0.9),
                    radius: 1.2,
                    colors: [
                      ctTurquesa.withValues(alpha: 0.14),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(1.1, 1.2),
                    radius: 1.3,
                    colors: [
                      ctEsmeralda.withValues(alpha: 0.16),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: SizedBox(
                    width: double.infinity,
                    child: Container(
                      padding: const EdgeInsets.all(26),
                      decoration: BoxDecoration(
                        color: ctTarjeta,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: ctBorde),
                        boxShadow: const [
                          BoxShadow(
                            color: Colors.black45,
                            blurRadius: 30,
                            offset: Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Marca
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              gradient: ctGradiente,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.dns_rounded,
                              color: Color(0xFF04241F),
                              size: 28,
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Control TI',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Text(
                            'SISTEMA DE EQUIPOS',
                            style: TextStyle(
                              fontSize: 10,
                              letterSpacing: 2.2,
                              fontWeight: FontWeight.w700,
                              color: ctTextoMudo,
                            ),
                          ),
                          const SizedBox(height: 18),
                          const Text(
                            'Iniciar sesión',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Gestión de equipos informáticos · UNP',
                            style: TextStyle(fontSize: 12, color: ctTextoMudo),
                          ),
                          const SizedBox(height: 6),
                          Tooltip(
                            message: config.baseUrl,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.dns_outlined,
                                  size: 14,
                                  color: ctTextoMudo,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    'Servidor: ${visibleServer(config.baseUrl)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: ctTextoMudo,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: auth.submitting
                                      ? null
                                      : _configurarServidor,
                                  style: TextButton.styleFrom(
                                    foregroundColor: ctTurquesa,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    minimumSize: const Size(0, 32),
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  child: const Text(
                                    'Cambiar',
                                    style: TextStyle(fontSize: 11),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          if (auth.error != null)
                            Container(
                              width: double.infinity,
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: ctPeligro.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: ctPeligro.withValues(alpha: 0.4),
                                ),
                              ),
                              child: Text(
                                auth.error!,
                                style: const TextStyle(
                                  color: ctPeligro,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                          TextField(
                            controller: _usuarioCtrl,
                            enabled: !auth.submitting,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Usuario o correo',
                              hintText: 'ej. admin',
                              prefixIcon: Icon(
                                Icons.person_outline,
                                color: ctTextoMudo,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _claveCtrl,
                            enabled: !auth.submitting,
                            obscureText: _ocultarClave,
                            onSubmitted: (_) => _ingresar(),
                            decoration: InputDecoration(
                              labelText: 'Contraseña',
                              hintText: '••••••••',
                              prefixIcon: const Icon(
                                Icons.lock_outline,
                                color: ctTextoMudo,
                              ),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _ocultarClave
                                      ? Icons.visibility_off
                                      : Icons.visibility,
                                  color: ctTextoMudo,
                                  size: 20,
                                ),
                                onPressed: () => setState(
                                  () => _ocultarClave = !_ocultarClave,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          const Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'La sesión se guarda de forma segura en este dispositivo.',
                              style: TextStyle(
                                fontSize: 11,
                                color: ctTextoMudo,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          BotonGradiente(
                            texto: auth.submitting ? 'Ingresando…' : 'Ingresar',
                            icono: Icons.login_rounded,
                            expandido: true,
                            onPressed: auth.submitting ? null : _ingresar,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
