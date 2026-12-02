import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ticontrol_flutter/shared/widgets/auto_refresh.dart';

void main() {
  testWidgets('refresca cada 10 segundos y muestra la última actualización', (
    tester,
  ) async {
    var llamadas = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: AutoRefresh(
          onRefresh: () async => llamadas++,
          child: const Text('Contenido'),
        ),
      ),
    );

    await tester.pump(const Duration(seconds: 9));
    expect(llamadas, 0);

    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(llamadas, 1);
    expect(find.textContaining('Actualizado'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('pausa en segundo plano y refresca al reanudar', (tester) async {
    var llamadas = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: AutoRefresh(
          onRefresh: () async => llamadas++,
          child: const Text('Contenido'),
        ),
      ),
    );

    await tester.pump(const Duration(seconds: 10));
    expect(llamadas, 1);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 30));
    expect(llamadas, 1);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(llamadas, 2);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('no solapa peticiones cuando una tarda más del intervalo', (
    tester,
  ) async {
    final pendiente = Completer<void>();
    var llamadas = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: AutoRefresh(
          interval: const Duration(seconds: 10),
          onRefresh: () {
            llamadas++;
            return pendiente.future;
          },
          child: const Text('Contenido'),
        ),
      ),
    );

    await tester.pump(const Duration(seconds: 10));
    await tester.pump(const Duration(seconds: 20));
    expect(llamadas, 1);

    pendiente.complete();
    await tester.pump();
    await tester.pump(const Duration(seconds: 10));
    expect(llamadas, 2);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('cancela el temporizador al destruir la vista', (tester) async {
    var llamadas = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: AutoRefresh(
          onRefresh: () async => llamadas++,
          child: const Text('Contenido'),
        ),
      ),
    );

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
    expect(llamadas, 0);
  });
}
