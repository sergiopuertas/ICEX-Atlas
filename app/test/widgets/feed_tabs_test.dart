import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/app_harness.dart';
import '../helpers/fakes.dart';

Map<String, dynamic> _page(String id, String nombre) => {
  'items': [
    postJson(
      id: id,
      autor: cardJson(id: 'u-$id', nombre: nombre),
    ),
  ],
  'destacadas': <Object>[],
  'next_cursor': null,
};

void main() {
  testWidgets('Inicio: «General» trae a toda la comunidad y «Siguiendo» solo a tu red', (t) async {
    final api = fullDemoApi();
    api.responders['get_feed_general'] = (_) => _page('g1', 'Persona Desconocida');
    api.responders['get_feed'] = (_) => _page('s1', 'Persona Seguida');
    await pumpApp(t, appHarness(api));
    expect(find.text('Persona Desconocida'), findsOneWidget, reason: 'General por defecto');
    expect(find.text('Persona Seguida'), findsNothing);

    Finder tab(String label) =>
        find.descendant(of: find.byKey(const Key('feed-scope')), matching: find.text(label));
    await t.tap(tab('Siguiendo'));
    await settleData(t);
    expect(find.text('Persona Seguida'), findsOneWidget);
    expect(find.text('Persona Desconocida'), findsNothing);

    await t.tap(tab('General'));
    await settleData(t);
    expect(find.text('Persona Desconocida'), findsOneWidget);
    expect(
      api.calls.where((c) => c.name == 'get_feed_general'),
      hasLength(1),
      reason: 'sin recargar',
    );
  });
}
