import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ticontrol_flutter/core/network/api_response.dart';
import 'package:ticontrol_flutter/shared/widgets/pagination_bar.dart';

void main() {
  test('Pagina interpreta el sobre DRF y conserva los enlaces', () {
    final pagina = Pagina<int>.fromJson({
      'count': 42,
      'next': 'https://api.test/api/equipos/?page=2',
      'previous': null,
      'results': [
        {'id': 1},
        {'id': 2},
      ],
    }, (json) => json['id']! as int);

    expect(pagina.count, 42);
    expect(pagina.results, [1, 2]);
    expect(pagina.tieneSiguiente, isTrue);
    expect(pagina.tieneAnterior, isFalse);
  });

  test('Pagina admite la respuesta directa de endpoints sin paginar', () {
    final pagina = Pagina<int>.fromJson([
      {'id': 3},
    ], (json) => json['id']! as int);

    expect(pagina.count, 1);
    expect(pagina.results, [3]);
    expect(pagina.tieneSiguiente, isFalse);
    expect(pagina.tieneAnterior, isFalse);
  });

  testWidgets('la barra notifica las páginas anterior y siguiente', (
    tester,
  ) async {
    final paginas = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BarraPaginacion(
            paginaActual: 2,
            total: 45,
            tamanoPagina: 20,
            tieneAnterior: true,
            tieneSiguiente: true,
            onCambiarPagina: paginas.add,
          ),
        ),
      ),
    );

    expect(find.text('Página 2 de 3 · 45 resultados'), findsOneWidget);
    await tester.tap(find.text('Anterior'));
    await tester.tap(find.text('Siguiente'));
    expect(paginas, [1, 3]);
  });
}
