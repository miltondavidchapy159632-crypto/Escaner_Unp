import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../theme.dart';
import '../widgets/widgets.dart';
import 'home_shell.dart';

/// Pantalla de acceso: tarjeta centrada sobre fondo oscuro con resplandores.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _usuarioCtrl = TextEditingController();
  final _claveCtrl = TextEditingController();
  bool _ocultarClave = true;
  bool _recordar = false;
  String? _error;

  @override
  void dispose() {
    _usuarioCtrl.dispose();
    _claveCtrl.dispose();
    super.dispose();
  }

  void _ingresar() {
    final usuario = _usuarioCtrl.text.trim().toLowerCase();
    final clave = _claveCtrl.text;

    final credenciales = {
      'admin': (
        'admin123',
        UsuarioApp(
            username: 'admin',
            nombre: 'Administrador TI',
            rol: RolUsuario.admin)
      ),
      'tecnico': (
        'tec123',
        UsuarioApp(
            username: 'tecnico', nombre: 'Luis García', rol: RolUsuario.tecnico)
      ),
      'psanchez': (
        'tec123',
        UsuarioApp(
            username: 'psanchez',
            nombre: 'Pedro Sánchez',
            rol: RolUsuario.tecnico)
      ),
      'rdiaz': (
        'tec123',
        UsuarioApp(
            username: 'rdiaz', nombre: 'Rosa Díaz', rol: RolUsuario.tecnico)
      ),
    };

    final datos = credenciales[usuario];
    if (datos == null || datos.$1 != clave) {
      setState(() => _error = 'Usuario o contraseña incorrectos.');
      return;
    }

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => HomeShell(usuario: datos.$2)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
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
                    Colors.transparent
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
                    Colors.transparent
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
                          offset: Offset(0, 10)),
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
                        child: const Icon(Icons.dns_rounded,
                            color: Color(0xFF04241F), size: 28),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Control TI',
                        style: TextStyle(
                            fontSize: 20, fontWeight: FontWeight.w800),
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
                            fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Gestión de equipos informáticos · UNP',
                        style: TextStyle(fontSize: 12, color: ctTextoMudo),
                      ),
                      const SizedBox(height: 16),
                      if (_error != null)
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: ctPeligro.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                                color: ctPeligro.withValues(alpha: 0.4)),
                          ),
                          child: Text(
                            _error!,
                            style: const TextStyle(
                                color: ctPeligro, fontSize: 12.5),
                          ),
                        ),
                      TextField(
                        controller: _usuarioCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Usuario',
                          hintText: 'ej. admin',
                          prefixIcon:
                              Icon(Icons.person_outline, color: ctTextoMudo),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _claveCtrl,
                        obscureText: _ocultarClave,
                        onSubmitted: (_) => _ingresar(),
                        decoration: InputDecoration(
                          labelText: 'Contraseña',
                          hintText: '••••••••',
                          prefixIcon: const Icon(Icons.lock_outline,
                              color: ctTextoMudo),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _ocultarClave
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                              color: ctTextoMudo,
                              size: 20,
                            ),
                            onPressed: () =>
                                setState(() => _ocultarClave = !_ocultarClave),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          SizedBox(
                            height: 30,
                            child: Checkbox(
                              value: _recordar,
                              activeColor: ctTurquesa,
                              onChanged: (v) =>
                                  setState(() => _recordar = v ?? false),
                            ),
                          ),
                          const Text('Recordarme',
                              style: TextStyle(
                                  fontSize: 12.5, color: ctTextoSuave)),
                          const Spacer(),
                          const Text(
                            '¿Olvidó su contraseña?',
                            style: TextStyle(fontSize: 12, color: ctTextoMudo),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      BotonGradiente(
                        texto: 'Ingresar',
                        icono: Icons.login_rounded,
                        expandido: true,
                        onPressed: _ingresar,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
