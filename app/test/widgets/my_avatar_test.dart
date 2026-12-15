import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/app_harness.dart';
import '../helpers/fakes.dart';

void main() {
  testWidgets('mis publicaciones ya cargadas muestran mi foto actual, no la de entonces', (
    t,
  ) async {
    final api = fullDemoApi()
      ..responders['me'] = (_) {
        final me = meJson();
        (me['profile'] as Map<String, dynamic>)['foto_path'] = 'u-1/nueva.jpg';
        return me;
      }
      ..responders['get_feed'] = (_) => {
        'items': [
          postJson(id: 'mio', autor: {...cardJson(), 'foto_path': 'u-1/antigua.jpg'}),
        ],
        'destacadas': <Object>[],
        'next_cursor': null,
      };
    await pumpApp(t, appHarness(api));
    final urls = t
        .widgetList<CachedNetworkImage>(find.byType(CachedNetworkImage))
        .map((i) => i.imageUrl)
        .toList();
    expect(urls.where((u) => u.contains('u-1/nueva.jpg')), isNotEmpty);
    expect(urls.where((u) => u.contains('u-1/antigua.jpg')), isEmpty);
    expect(find.byKey(const ValueKey('mio')), findsOneWidget);
  });
}
