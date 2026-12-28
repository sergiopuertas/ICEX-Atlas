import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icex_atlas/core/errors/failure.dart';

import '../helpers/app_harness.dart';
import '../helpers/fakes.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  Future<void> say(WidgetTester t, String text) async {
    await t.enterText(find.byKey(const Key('search-input')), text);
    await t.tap(find.byKey(const Key('search-send')));
    await settleData(t);
  }

  Future<FakeApiClient> open(WidgetTester t, {FakeApiClient? api, Size? size}) async {
    final a = api ?? fullDemoApi();
    await pumpApp(t, appHarness(a), location: '/orientador', size: size ?? const Size(390, 2400));
    return a;
  }

  testWidgets('busca publicaciones y no llama a la IA', (t) async {
    final api = await open(t);
    expect(find.byKey(const Key('orientador-chat')), findsNothing);
    expect(api.count('search_posts'), 0);

    await say(t, 'Prácticas de energía en México');
    final p = api.last('search_posts').params;
    expect(p['p_textos'], ['Prácticas']);
    expect(p['p_pais'], 'México');
    expect(p['p_sector'], 'Energía');
    expect(p['p_cursor'], isNull);
    expect(find.text('He encontrado 12 publicaciones. ¿Afinamos?'), findsOneWidget);
    expect(find.textContaining('Resultado s0'), findsOneWidget);
    expect(api.count('orientador'), 0);
  });

  testWidgets('afina escribiendo, con un filtro propuesto y quitando una etiqueta', (t) async {
    final api = await open(t);
    await say(t, 'prácticas');
    // «México · 12» no reduce nada (son todas), así que no se propone.
    expect(find.text('México · 12'), findsNothing);
    await t.tap(find.text('Alemania · 4'));
    await settleData(t);
    expect(api.last('search_posts').params['p_pais'], 'Alemania');
    expect(api.last('search_posts').params['p_textos'], ['prácticas']);
    expect(find.text('Alemania · 4'), findsNothing, reason: 'ya está aplicado');

    await say(t, 'ingeniería');
    expect(api.last('search_posts').params['p_textos'], ['prácticas', 'ingeniería']);

    await t.tap(find.byTooltip('Quitar «Alemania»'));
    await settleData(t);
    expect(api.last('search_posts').params['p_pais'], isNull);
    expect(api.last('search_posts').params['p_textos'], ['prácticas', 'ingeniería']);

    await t.tap(find.byKey(const Key('search-restart')));
    await settleData(t);
    expect(find.text('Prueba con'), findsOneWidget);
    expect(find.byKey(const Key('search-answer')), findsNothing);
  });

  testWidgets('un ejemplo lanza la búsqueda', (t) async {
    final api = await open(t);
    await t.tap(find.text('Ofertas en Alemania'));
    await settleData(t);
    expect(api.last('search_posts').params['p_tipo'], 'oportunidad_laboral');
    expect(api.last('search_posts').params['p_pais'], 'Alemania');
  });

  testWidgets('un saludo pide más pistas sin buscar', (t) async {
    final api = await open(t);
    await say(t, 'hola');
    expect(find.textContaining('Necesito alguna pista más'), findsOneWidget);
    expect(api.count('search_posts'), 0);
  });

  testWidgets('sin resultados sugiere quitar filtros', (t) async {
    await open(
      t,
      api: fullDemoApi()..responders['search_posts'] = (_) => searchPostsJson(total: 0, next: null),
    );
    await say(t, 'zzz');
    expect(find.textContaining('Quita algún filtro'), findsOneWidget);
  });

  testWidgets('si falla, se puede reintentar sin perder la búsqueda', (t) async {
    final api = fullDemoApi()..responders['search_posts'] = failWith(const NetworkFailure());
    await open(t, api: api);
    await say(t, 'prácticas');
    expect(find.text('prácticas'), findsOneWidget);
    api.responders['search_posts'] = (_) => searchPostsJson();
    await t.tap(find.text('Reintentar'));
    await settleData(t);
    expect(find.byKey(const Key('search-answer')), findsOneWidget);
  });

  testWidgets('carga más al llegar al final y conserva el total', (t) async {
    final api = fullDemoApi()
      ..responders['search_posts'] = (p) => p['p_cursor'] == null
          ? searchPostsJson()
          : {...searchPostsJson(prefix: 'z', next: null, facets: false), 'total': null};
    await open(t, api: api, size: Screens.phone);
    await say(t, 'prácticas');
    await t.drag(find.byType(ListView).last, const Offset(0, -1500));
    await settleData(t);
    expect(api.last('search_posts').params['p_cursor'], 's2');
    expect(api.count('search_posts'), 2);
  });

  testWidgets('una respuesta lenta no pisa a la búsqueda más reciente', (t) async {
    final slow = Completer<Object?>();
    final api = fullDemoApi()
      ..responders['search_posts'] = (p) =>
          p['p_pais'] == null ? slow.future : searchPostsJson(prefix: 'nuevo');
    await open(t, api: api);
    await say(t, 'prácticas');
    await say(t, 'Alemania');
    slow.complete(searchPostsJson(prefix: 'viejo'));
    await settleData(t);
    expect(find.textContaining('Resultado nuevo0'), findsOneWidget);
    expect(find.textContaining('Resultado viejo0'), findsNothing);
  });
}
