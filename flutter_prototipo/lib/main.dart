import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/config/env.dart';
import 'package:ticontrol_flutter/core/router/app_router.dart';
import 'package:ticontrol_flutter/core/theme/theme.dart';

/// Sistema de Control TI — cliente Flutter (Android, Windows y Web).
void main() {
  if (kIsWeb && !Env.webEsSeguro) {
    runApp(
      MaterialApp(
        theme: buildTemaOscuro(),
        home: const Scaffold(
          body: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Abra Control TI mediante HTTPS o desde localhost para proteger su sesión.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
    );
    return;
  }
  runApp(const ProviderScope(child: TicontrolApp()));
}

class TicontrolApp extends ConsumerWidget {
  const TicontrolApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Control TI',
      debugShowCheckedModeBanner: false,
      theme: buildTemaOscuro(),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
