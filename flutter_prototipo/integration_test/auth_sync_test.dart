import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/core/storage/token_storage.dart';
import 'package:ticontrol_flutter/features/perfil/presentation/perfil_screen.dart';
import 'package:ticontrol_flutter/main.dart' as app;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SecureTokenStorage().clear());

  testWidgets('solicitante autenticado conserva su alcance y menú', (
    tester,
  ) async {
    await _prepararVentana(tester);
    await _abrirAplicacion(tester);
    await _iniciarSesion(tester, 'jperez', 'sol123');

    expect(find.text('Hola, Juan Pérez'), findsOneWidget);
    expect(find.text('Equipos a mi cargo'), findsOneWidget);
    expect(find.text('Mis equipos'), findsOneWidget);
    expect(find.text('Mantenimiento'), findsNothing);
    expect(find.text('Usuarios'), findsNothing);

    await tester.tap(find.text('Solicitudes'));
    await tester.pumpAndSettle();
    expect(find.text('Mis solicitudes de soporte'), findsOneWidget);
    expect(find.text('Nueva solicitud'), findsOneWidget);
  });

  testWidgets('técnico autenticado accede a mantenimiento y solicitudes', (
    tester,
  ) async {
    await _prepararVentana(tester);
    await _abrirAplicacion(tester);
    await _iniciarSesion(tester, 'tecnico', 'tec123');

    expect(find.text('Hola, Luis García'), findsOneWidget);
    expect(find.text('Mis intervenciones'), findsOneWidget);
    expect(find.text('Mantenimiento'), findsOneWidget);
    expect(find.text('Mis equipos'), findsNothing);

    await tester.tap(find.text('Solicitudes'));
    await tester.pumpAndSettle();
    expect(find.text('Bandeja de solicitudes'), findsOneWidget);
    expect(find.text('Nueva solicitud'), findsNothing);
  });

  testWidgets('administrador autenticado consulta el inventario compartido', (
    tester,
  ) async {
    await _prepararVentana(tester);
    await _abrirAplicacion(tester);
    await _iniciarSesion(tester, 'admin', 'admin123');

    expect(find.text('Usuarios activos'), findsOneWidget);
    expect(find.text('Usuarios'), findsOneWidget);

    await tester.tap(find.text('Equipos'));
    await tester.pumpAndSettle();
    expect(find.text('Inventario de equipos'), findsOneWidget);
    expect(find.text('TI-LAP-001'), findsOneWidget);
  });

  testWidgets('un cambio externo se refleja en el perfil en 10 segundos', (
    tester,
  ) async {
    await _prepararVentana(tester);
    await _abrirAplicacion(tester);
    await _iniciarSesion(tester, 'admin', 'admin123');
    await tester.tap(find.text('Mi perfil'));
    await tester.pumpAndSettle();
    expect(find.text('Administrador TI'), findsOneWidget);

    final contenedor = ProviderScope.containerOf(
      tester.element(find.byType(PerfilScreen)),
    );
    await tester.runAsync(() async {
      final respuesta = await contenedor
          .read(apiClientProvider)
          .dio
          .patch<dynamic>(
            'perfil/',
            data: {'first_name': 'Administrador Sincronizado'},
          );
      expect(respuesta.statusCode, 200);
    });

    await tester.pump(const Duration(seconds: 11));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 2)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Administrador Sincronizado TI'), findsOneWidget);
  });
}

Future<void> _prepararVentana(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(1400, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

Future<void> _abrirAplicacion(WidgetTester tester) async {
  await app.main();
  await tester.pumpAndSettle();
  expect(find.text('Iniciar sesión'), findsOneWidget);
}

Future<void> _iniciarSesion(
  WidgetTester tester,
  String usuario,
  String clave,
) async {
  final campos = find.byType(TextField);
  await tester.enterText(campos.at(0), usuario);
  await tester.enterText(campos.at(1), clave);
  await tester.tap(find.text('Ingresar'));
  await tester.pumpAndSettle();
  expect(find.textContaining('Hola,'), findsOneWidget);
}
