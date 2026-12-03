import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:ticontrol_flutter/core/config/server_config.dart';
import 'package:ticontrol_flutter/core/providers.dart';
import 'package:ticontrol_flutter/core/storage/token_storage.dart';
import 'package:ticontrol_flutter/shared/widgets/server_config_dialog.dart';

void main() {
  group('normalizeApiBaseUrl', () {
    test('agrega el esquema y la ruta /api/', () {
      expect(
        normalizeApiBaseUrl('192.168.100.10:8010'),
        'http://192.168.100.10:8010/api/',
      );
    });

    test('respeta una URL que ya termina en /api/', () {
      expect(
        normalizeApiBaseUrl(' http://192.168.100.10:8010/api/ '),
        'http://192.168.100.10:8010/api/',
      );
    });

    test('agrega la barra final cuando falta', () {
      expect(
        normalizeApiBaseUrl('http://192.168.100.10:8010/api'),
        'http://192.168.100.10:8010/api/',
      );
    });

    test('agrega /api/ a una URL sin ruta', () {
      expect(
        normalizeApiBaseUrl('http://192.168.100.10:8010/'),
        'http://192.168.100.10:8010/api/',
      );
    });

    test('rechaza direcciones vacías o con esquema no permitido', () {
      expect(() => normalizeApiBaseUrl(''), throwsFormatException);
      expect(
        () => normalizeApiBaseUrl('ftp://192.168.100.10:8010/api/'),
        throwsFormatException,
      );
    });

    test('rechaza parámetros y credenciales', () {
      expect(
        () => normalizeApiBaseUrl('http://192.168.100.10:8010/api/?token=abc'),
        throwsFormatException,
      );
      expect(
        () => normalizeApiBaseUrl('http://admin:admin@192.168.100.10:8010/'),
        throwsFormatException,
      );
    });
  });

  group('ServerConfigController', () {
    test('guarda, carga y restablece la URL personalizada', () async {
      final storage = MemoryServerConfigStorage();
      final container = ProviderContainer(
        overrides: [serverConfigStorageProvider.overrideWithValue(storage)],
      );
      addTearDown(container.dispose);

      final controller = container.read(serverConfigProvider.notifier);
      expect(container.read(serverConfigProvider).hasCustomUrl, isFalse);

      await controller.save('192.168.100.10:8010');
      expect(
        container.read(serverConfigProvider).baseUrl,
        'http://192.168.100.10:8010/api/',
      );
      expect(await storage.readBaseUrl(), 'http://192.168.100.10:8010/api/');

      final secondContainer = ProviderContainer(
        overrides: [serverConfigStorageProvider.overrideWithValue(storage)],
      );
      addTearDown(secondContainer.dispose);
      await secondContainer.read(serverConfigProvider.notifier).load();
      expect(
        secondContainer.read(serverConfigProvider).baseUrl,
        'http://192.168.100.10:8010/api/',
      );

      await controller.reset();
      expect(container.read(serverConfigProvider).hasCustomUrl, isFalse);
      expect(await storage.readBaseUrl(), isNull);
    });
  });

  testWidgets('el diálogo guarda la URL y cierra', (tester) async {
    final storage = MemoryServerConfigStorage();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          serverConfigStorageProvider.overrideWithValue(storage),
          tokenStorageProvider.overrideWithValue(MemoryTokenStorage()),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showServerConfigDialog(context),
                child: const Text('Abrir servidor'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Abrir servidor'));
    await tester.pumpAndSettle();
    expect(find.text('Servidor de la API'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '192.168.100.10:8010');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(find.text('Abrir servidor'), findsOneWidget);
    expect(await storage.readBaseUrl(), 'http://192.168.100.10:8010/api/');
  });
}
