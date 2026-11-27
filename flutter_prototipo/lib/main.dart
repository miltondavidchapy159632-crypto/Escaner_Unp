import 'package:material_ui/material_ui.dart';

import 'screens/login_screen.dart';
import 'theme.dart';

/// Sistema de Control TI — prototipo Flutter (tema oscuro turquesa).
void main() {
  runApp(const TicontrolApp());
}

class TicontrolApp extends StatelessWidget {
  const TicontrolApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Control TI',
      debugShowCheckedModeBanner: false,
      theme: buildTemaOscuro(),
      home: const LoginScreen(),
    );
  }
}
