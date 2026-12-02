import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ticontrol_flutter/core/network/api_exception.dart';
import 'package:ticontrol_flutter/features/equipos/data/equipos_repository.dart';
import 'package:ticontrol_flutter/features/equipos/domain/ficha_equipo.dart';
import 'package:ticontrol_flutter/features/escaner/presentation/escaner_screen.dart';
import 'package:ticontrol_flutter/shared/models/models.dart';

void main() {
  testWidgets('la entrada manual consulta una ficha normalizando el código', (
    tester,
  ) async {
    String? codigoConsultado;
    final ficha = FichaEquipo(
      equipo: Equipo(
        codigo: 'TI-LAP-001',
        tipo: 'LAPTOP',
        marca: 'Lenovo',
        modelo: 'ThinkPad',
        serie: 'SERIE-001',
        fechaAdquisicion: '10/01/2026',
        estado: EstadoEquipo.operativo,
        ubicacion: 'Oficina',
        facultadId: 1,
        facultadNombre: 'Facultad de prueba',
      ),
      historial: const [],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          fichaEquipoProvider('TI-LAP-001').overrideWith((ref) async {
            codigoConsultado = 'TI-LAP-001';
            return ficha;
          }),
        ],
        child: const MaterialApp(home: Scaffold(body: EscanerScreen())),
      ),
    );

    expect(
      find.textContaining('Lector USB: deje el cursor aquí'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField), ' ti-lap-001 ');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(codigoConsultado, 'TI-LAP-001');
    expect(find.text('TI-LAP-001'), findsOneWidget);
    expect(find.text('Lenovo ThinkPad'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('un 404 del escáner muestra el error sin inventar la ficha', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          fichaEquipoProvider('FUERA-001').overrideWith(
            (ref) async => throw ApiException(
              'El equipo no existe o no está disponible para tu cuenta.',
              statusCode: 404,
            ),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: EscanerScreen())),
      ),
    );

    await tester.enterText(find.byType(TextField), 'FUERA-001');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(
      find.text('El equipo no existe o no está disponible para tu cuenta.'),
      findsOneWidget,
    );
    expect(find.text('Imprimir etiqueta'), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
