import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ticontrol_flutter/core/network/api_exception.dart';
import 'package:ticontrol_flutter/core/network/api_response.dart';
import 'package:ticontrol_flutter/features/asignaciones/data/asignaciones_repository.dart';
import 'package:ticontrol_flutter/features/asignaciones/presentation/mis_equipos_screen.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';

void main() {
  Future<void> cargarPantalla(
    WidgetTester tester,
    List<Asignacion> datos,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          misEquiposProvider(const MisEquiposConsulta()).overrideWith(
            (ref) async => Pagina(count: datos.length, results: datos),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: MisEquiposScreen())),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('muestra las asignaciones activas personales', (tester) async {
    await cargarPantalla(tester, [
      Asignacion(
        id: 4,
        equipoCodigo: 'TI-001',
        equipoDescripcion: 'Laptop Lenovo ThinkPad',
        responsableId: 7,
        responsableNombre: 'Ana Pérez',
        responsableDetalle: 'Ana Pérez · @aperez',
        fechaEntrega: '10/01/2026',
        fechaPrevista: '10/02/2026',
      ),
    ]);

    expect(find.text('TI-001'), findsOneWidget);
    expect(find.text('Laptop Lenovo ThinkPad'), findsOneWidget);
    expect(
      find.text('Entrega 10/01/2026 · prevista 10/02/2026'),
      findsOneWidget,
    );
  });

  testWidgets('muestra un estado vacío claro cuando no hay asignaciones', (
    tester,
  ) async {
    await cargarPantalla(tester, const []);

    expect(find.text('No tienes equipos asignados'), findsOneWidget);
  });

  testWidgets('normaliza el mensaje de error de la API', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          misEquiposProvider(const MisEquiposConsulta()).overrideWith(
            (ref) async => throw ApiException(
              'No se pudo conectar con el servidor.',
              statusCode: 503,
            ),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: MisEquiposScreen())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No se pudo conectar con el servidor.'), findsOneWidget);
  });
}
