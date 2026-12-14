import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/app_harness.dart';
import '../helpers/fakes.dart';

void main() {
  testWidgets('Mapa: tú sales con tu propio icono y no repetido entre los demás', (t) async {
    final api = fullDemoApi()
      ..responders['map_clusters'] = (_) => {
        'clusters': [
          {'lat': 40.4, 'lng': -3.7, 'count': 1, 'alumni': cardJson()},
          {
            'lat': 48.8,
            'lng': 2.3,
            'count': 1,
            'alumni': cardJson(id: 'u-8', nombre: 'Sara Molina'),
          },
        ],
        'clubs': <Object>[],
        'total': 2,
        'me': {'lat': 40.4, 'lng': -3.7, ...cardJson()},
      };
    await pumpApp(t, appHarness(api), location: '/mapa');
    await settleData(t);
    expect(find.byKey(const Key('map-me')), findsOneWidget);
    expect(find.text('Tú'), findsOneWidget);
    expect(find.byKey(const Key('map-add-city')), findsNothing);
  });

  testWidgets('Mapa: sin ciudad en el perfil se invita a ponerla', (t) async {
    await pumpApp(t, appHarness(fullDemoApi()), location: '/mapa');
    await settleData(t);
    expect(find.byKey(const Key('map-me')), findsNothing);
    expect(find.byKey(const Key('map-add-city')), findsOneWidget);
    await t.tap(find.text('Añadir'));
    await settleData(t);
    expect(find.text('Editar perfil'), findsWidgets);
  });

  testWidgets('Mapa: se cambia entre toda la comunidad y mi red', (t) async {
    final api = fullDemoApi();
    await pumpApp(t, appHarness(api), location: '/mapa');
    await settleData(t);
    expect(find.byKey(const Key('map-scope')), findsOneWidget);
    expect(find.text('Toda la comunidad'), findsOneWidget);
    expect(api.last('map_clusters').params['p_red'], isFalse);

    await t.tap(find.text('Mi red'));
    await settleData(t);
    expect(api.last('map_clusters').params['p_red'], isTrue);

    await t.tap(find.text('Toda la comunidad'));
    await settleData(t);
    expect(api.last('map_clusters').params['p_red'], isFalse);
  });

  testWidgets('Mapa: «Mi red» vacía lo explica en lugar de mostrar un mapa sin nada', (t) async {
    final api = fullDemoApi()
      ..responders['map_clusters'] = (p) => {
        'clusters': p['p_red'] == true
            ? <Object>[]
            : [
                {'lat': 48.8, 'lng': 2.3, 'count': 1, 'alumni': cardJson(id: 'u-8')},
              ],
        'clubs': <Object>[],
        'total': p['p_red'] == true ? 0 : 1,
      };
    await pumpApp(t, appHarness(api), location: '/mapa');
    await settleData(t);
    expect(find.byKey(const Key('map-network-empty')), findsNothing);
    await t.tap(find.text('Mi red'));
    await settleData(t);
    expect(find.byKey(const Key('map-network-empty')), findsOneWidget);
  });
}
