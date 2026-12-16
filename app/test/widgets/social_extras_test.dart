import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:icex_atlas/core/config/app_env.dart';

import '../helpers/app_harness.dart';
import '../helpers/fakes.dart';

const _javi = '01900000-0000-7000-8000-0000000000b2';
const _club = '01900000-0000-7000-8000-0000000000c1';

/// Menciones, guardados, contacto y compartir enlaces.
void main() {
  group('Menciones', () {
    testWidgets('al escribir @ salen socios y clubs; al publicar va el marcado', (t) async {
      final api = fullDemoApi();
      api.responders['mention_suggestions'] = (p) => {
        'socios': [cardJson(id: _javi, nombre: 'Javier Martín', following: true)],
        'clubs': [
          {'id': _club, 'nombre': 'Club Lima', 'ciudad': 'Lima', 'miembros_count': 12},
        ],
      };
      api.responders['create_post'] = (p) => {
        ...postJson(id: p['p_id'] as String),
        'texto': p['p_texto'],
        'autor': cardJson(),
      };
      await pumpApp(t, appHarness(api));
      // Se abre encima del feed (al publicar, el compositor se cierra con pop).
      GoRouter.of(t.element(find.byType(Navigator).first)).push<void>('/publicar').ignore();
      await settleData(t);
      await t.enterText(find.byKey(const Key('composer-text')), 'Gracias @Jav');
      await t.pump(const Duration(milliseconds: 300));
      await settleData(t);
      expect(find.byKey(const Key('mention-suggestions')), findsOneWidget);
      expect(api.last('mention_suggestions').params['p_query'], 'Jav');
      await t.tap(find.byKey(const ValueKey('mention-u-$_javi')));
      await t.pump();
      // El club desde el botón @ de la barra.
      await t.tap(find.byKey(const Key('composer-mention')));
      await t.pump(const Duration(milliseconds: 300));
      await settleData(t);
      await t.tap(find.byKey(const ValueKey('mention-c-$_club')));
      await t.pump();
      expect(find.byKey(const Key('mention-suggestions')), findsNothing);
      await t.tap(find.byKey(const Key('composer-publish')));
      await settleData(t);
      expect(
        api.last('create_post').params['p_texto'],
        'Gracias @[Javier Martín](u:$_javi) @[Club Lima](c:$_club)',
      );
    });

    testWidgets('en el feed la mención se ve como @Nombre y abre el perfil', (t) async {
      final api = fullDemoApi();
      api.responders['get_feed'] = (_) => {
        'items': [
          {...postJson(id: 'pm'), 'texto': 'Hola @[Javier Martín](u:$_javi), ¿hablamos?'},
        ],
        'destacadas': <Object>[],
        'next_cursor': null,
      };
      await pumpApp(t, appHarness(api));
      expect(_richTextContaining('@Javier Martín'), findsOneWidget);
      expect(_richTextContaining('(u:'), findsNothing);
      await goTo(t, '/socio/$_javi');
      // Se resuelve por id y luego se abre el perfil normal (por slug).
      expect(
        api.calls.where((c) => c.name == 'get_profile').map((c) => c.params['p_user']),
        contains(_javi),
      );
      expect(find.text('Javier Martín Jiménez'), findsWidgets);
    });
  });

  group('Guardados', () {
    testWidgets('guardar desde ⋯ y verlo en Guardados', (t) async {
      final api = fullDemoApi();
      api.responders['save_post'] = (_) => {'guardado': true};
      api.responders['get_saved_posts'] = (_) => {
        'items': [
          {...postJson(id: 'p0'), 'guardado': true},
        ],
        'next_cursor': null,
      };
      await pumpApp(t, appHarness(api));
      await t.tap(find.byTooltip('Más opciones').first);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('post-save')));
      await settleData(t);
      expect(api.last('save_post').params['p_post'], 'p0');
      expect(find.text('Guardada. La tienes en «Guardados».'), findsOneWidget);
      await goTo(t, '/guardados');
      expect(find.text('Guardados'), findsWidgets);
      expect(find.byKey(const ValueKey('saved-p0')), findsOneWidget);
    });
  });

  group('Contacto', () {
    testWidgets('el perfil enseña los datos de contacto que llegan', (t) async {
      final api = fullDemoApi();
      final base = api.responders['get_profile']!;
      api.responders['get_profile'] = (p) => {
        ...(base(p)! as Map<String, dynamic>),
        'contacto': {'linkedin': 'https://www.linkedin.com/in/javier', 'web': 'https://javier.es'},
      };
      await pumpApp(t, appHarness(api), location: '/perfil/ana-ortega-u-2');
      await t.scrollUntilVisible(
        find.byKey(const Key('contact-linkedin')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Información de contacto'), findsOneWidget);
      expect(find.text('linkedin.com/in/javier'), findsOneWidget);
      expect(find.byKey(const Key('contact-email')), findsNothing);
    });
  });

  group('Compartir', () {
    testWidgets('copiar el enlace de una publicación', (t) async {
      String? copied;
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
        if (c.method == 'Clipboard.setData') {
          copied = (c.arguments as Map)['text'] as String?;
        }
        return null;
      });
      addTearDown(
        () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await pumpApp(t, appHarness(fullDemoApi(), env: _shareEnv));
      await t.tap(find.byTooltip('Más opciones').first);
      await t.pumpAndSettle();
      await t.tap(find.text('Copiar enlace'));
      await t.pumpAndSettle();
      expect(copied, 'https://atlas.icex-alumni.com/p/p0');
      expect(find.text('Enlace copiado'), findsOneWidget);
    });

    testWidgets('por defecto no se ofrece compartir fuera de la app', (t) async {
      await pumpApp(t, appHarness(fullDemoApi()));
      await t.tap(find.byTooltip('Más opciones').first);
      await t.pumpAndSettle();
      expect(find.text('Copiar enlace'), findsNothing);
      expect(find.text('Compartir fuera de la app'), findsNothing);
      expect(find.byKey(const Key('post-save')), findsOneWidget);
    });
  });
}

/// Entorno con compartir fuera encendido (`EXTERNAL_SHARE=true`).
const _shareEnv = AppEnv(
  supabaseUrl: 'http://x',
  supabaseAnonKey: 'k',
  oidcProvider: 'custom:icex-alumni',
  authRedirect: 'x://y',
  environment: 'test',
  mapTileUrl: '',
  externalShare: true,
);

/// Busca por el texto visible (sin las etiquetas de accesibilidad de las menciones).
Finder _richTextContaining(String fragment) => find.byWidgetPredicate(
  (w) => w is RichText && w.text.toPlainText(includeSemanticsLabels: false).contains(fragment),
);
