import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:icex_atlas/core/config/app_env.dart';
import 'package:icex_atlas/core/db/app_database.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/core/router/app_router.dart';
import 'package:icex_atlas/core/theme/icex_theme.dart';
import 'package:icex_atlas/features/notifications/presentation/in_app_alert_host.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';

import 'fakes.dart';

/// Arnés de la APP COMPLETA (router, barra superior, navegación inferior y tema reales)
/// sobre un backend falso con datos de demostración. Lo usan los tests de rendimiento,
/// de diseño en distintos tamaños, de accesibilidad y las capturas.

/// Tamaños de pantalla representativos (puntos lógicos).
abstract final class Screens {
  static const small = Size(320, 568); // iPhone SE (1.ª gen.), Android pequeño
  static const phone = Size(390, 844); // iPhone 14/15
  static const android = Size(412, 915); // Pixel 7
  static const tablet = Size(800, 1280);
  static const Map<String, Size> all = {
    'pequeño': small,
    'iPhone': phone,
    'Android': android,
    'tablet': tablet,
  };
}

String _ago(int minutes) =>
    DateTime.now().toUtc().subtract(Duration(minutes: minutes)).toIso8601String();

const longText =
    'Después de tres años en Singapur, vuelvo a Madrid para incorporarme al equipo de '
    'desarrollo internacional. Quiero dar las gracias a todas las personas de la 42ª '
    'promoción que me ayudaron a preparar la Fase II: las entrevistas simuladas, los '
    'consejos sobre cómo presentar el proyecto y, sobre todo, las conversaciones a las tantas '
    'cuando no sabía si iba a salir bien. Si alguien está preparando su destino en el '
    'sudeste asiático, escribidme: os cuento lo que me habría gustado saber antes de '
    'llegar, desde la vivienda hasta cómo funcionan las cámaras de comercio de la zona.';

/// Backend falso con respuestas para todas las pantallas principales.
FakeApiClient fullDemoApi({int posts = 6}) => FakeApiClient({
  'me': (_) => meJson(),
  'get_feed': (_) => {
    'items': [
      for (var i = 0; i < posts; i++)
        {
          ...postJson(
            id: 'p$i',
            createdAt: _ago(15 + i * 40),
            tipo: i == 1 ? 'oportunidad_laboral' : (i == 3 ? 'evento' : 'general'),
            autor: cardJson(
              id: 'u-${i + 2}',
              nombre: ['Javier Martín Jiménez', 'Inés Domínguez Gil', 'Laura Gil Navarro'][i % 3],
              promocion: 40 + i,
            ),
          ),
          if (i == 0) 'texto': longText,
        },
    ],
    'destacadas': [
      {
        ...postJson(id: 'n1', tipo: 'novedad_oficial'),
        'titulo': 'Reunión Anual ICEX Alumni 2026',
        'texto': 'Sede de ICEX en Madrid y en streaming.',
      },
    ],
    'next_cursor': null,
  },
  'get_news': (_) => {'items': <Object>[], 'next_cursor': null},
  'search_posts': (_) => searchPostsJson(),
  'community_stats': (_) => {'alumni': 6340, 'activos': 5120, 'paises': 82, 'promociones': 51},
  'suggestions': (_) => [
    for (var i = 0; i < 4; i++)
      cardJson(id: 'u-s$i', nombre: 'Persona Sugerida $i', promocion: 30 + i, empresa: 'Cepsa'),
  ],
  'search_directory': (_) => {
    'items': [
      for (var i = 0; i < 12; i++)
        cardJson(id: 'u-d$i', nombre: 'Alumni Directorio Número $i', promocion: 20 + i),
    ],
    'total': 640,
    'next_cursor': 'x',
  },
  'unread_counts': (_) => {'mensajes': 3, 'notificaciones': 2},
  'list_conversations': (_) => {
    'items': [
      for (var i = 0; i < 6; i++)
        {
          'id': 'c$i',
          'categoria': ['mentoria', 'networking', 'evento'][i % 3],
          'no_leidos': i == 0 ? 2 : 0,
          'ultimo_mensaje_en': _ago(5 + i * 300),
          'ultimo_mensaje_preview': 'La primera semana es intensa pero merece la pena',
          'otro': cardJson(id: 'u-c$i', nombre: 'Contacto Número $i'),
        },
    ],
    'next_cursor': null,
  },
  'get_conversation': (_) => {'id': 'c0', 'categoria': 'mentoria', 'otro': cardJson(id: 'u-2')},
  'get_messages': (_) => {
    'items': [
      for (var i = 0; i < 8; i++)
        {
          ...messageJson(
            '01900000-0000-7000-8000-0000000001${i.toString().padLeft(2, '0')}',
            conv: 'c0',
            from: i.isEven ? 'u-2' : 'u-1',
            cuerpo: 'Mensaje $i de la conversación',
          ),
          'created_at': _ago(60 - i),
        },
    ],
    'has_more': false,
  },
  'mark_read': (_) => null,
  'heartbeat': (_) => null,
  'get_profile': (_) => {
    ...cardJson(id: 'u-2', nombre: 'Javier Martín Jiménez', promocion: 42),
    'bio': longText,
    'posts_count': 12,
    'follows_me': true,
    'experiences': [
      {'id': 'e1', 'empresa': 'Sener', 'cargo': 'Export Manager', 'desde': '2021-01-01'},
    ],
  },
  'get_user_posts': (_) => {
    'items': [postJson(id: 'pu1')],
    'next_cursor': null,
  },
  'list_notifications': (_) => {
    'items': [
      {
        'id': 'n1',
        'tipo': 'comentario',
        'created_at': _ago(30),
        'actores': [cardJson(id: 'u-2')],
      },
    ],
    'no_leidas': 1,
  },
  'mark_notifications_read': (_) => 0,
  'get_post': (_) => {...postJson(id: 'p0'), 'texto': longText},
  'get_comments': (_) => {
    'items': [
      {
        'id': 'k1',
        'post_id': 'p0',
        'texto': '¡Enhorabuena! Escríbeme cuando llegues a Madrid.',
        'created_at': _ago(10),
        'autor': cardJson(id: 'u-9', nombre: 'Marta Ruiz Peña'),
      },
    ],
    'next_cursor': null,
  },
  'map_clusters': (_) => {'clusters': <Object>[], 'clubs': <Object>[], 'total': 0},
  'list_follows': (p) => {
    'items': [
      for (var i = 0; i < 8; i++)
        {
          ...cardJson(
            id: p['p_direction'] == 'siguiendo' ? 'u-sg$i' : 'u-sd$i',
            nombre: p['p_direction'] == 'siguiendo' ? 'Seguida Número $i' : 'Seguidor Número $i',
            empresa: 'Indra',
          ),
          'is_following': i.isEven,
        },
    ],
    'next_cursor': null,
  },
  'follow': (_) => {'is_following': true, 'seguidores_count': 1},
  'unfollow': (_) => {'is_following': false, 'seguidores_count': 0},
});

/// Respuesta de `api.search_posts`: 3 publicaciones de 12 y filtros para afinar.
Map<String, dynamic> searchPostsJson({
  int total = 12,
  String? next = 's2',
  String prefix = 's',
  bool facets = true,
}) => {
  'items': [
    for (var i = 0; i < 3 && i < total; i++)
      {...postJson(id: '$prefix$i'), 'texto': 'Resultado $prefix$i'},
  ],
  'total': total,
  'next_cursor': next,
  if (facets)
    'facetas': {
      'tipos': [
        {'valor': 'oportunidad_laboral', 'n': 7},
        {'valor': 'evento', 'n': 5},
      ],
      'paises': [
        {'valor': 'México', 'n': 12},
        {'valor': 'Alemania', 'n': 4},
      ],
      'sectores': [
        {'valor': 'Energía', 'n': 6},
      ],
    },
};

/// Recién llegada a la beta: sin foto, puesto, ciudad, sector, bio ni trayectoria.
Map<String, dynamic> newcomerMe() => {
  'user_id': 'u-1',
  'role': 'socio',
  'origen': 'beta',
  'profile': {
    ...cardJson(nombre: 'Nora Nueva', promocion: 0, cargo: null, empresa: null),
    'ciudad': null,
    'pais': null,
    'sector': null,
    'seguidores_count': 0,
    'siguiendo_count': 0,
    'bio': null,
    'experiences': <Object>[],
    'acepta_sugerencias': true,
  },
};

Map<String, dynamic> highlight(String id, String nombre) => {
  ...postJson(
    id: id,
    autor: cardJson(id: 'u-$id', nombre: nombre),
  ),
  'texto': 'Publicación destacada de $nombre',
};

/// Primer día en la beta: feed vacío (o corto) y lo destacado de la comunidad.
FakeApiClient coldApi({int posts = 0, Map<String, dynamic>? me}) {
  final api = fullDemoApi(posts: posts);
  api.responders['me'] = (_) => me ?? newcomerMe();
  api.responders['get_feed'] = (_) => {
    'items': [for (var i = 0; i < posts; i++) postJson(id: 'p$i')],
    'destacadas': <Object>[],
    'next_cursor': null,
  };
  api.responders['community_highlights'] = (_) => [
    highlight('h1', 'Carmen Destacada'),
    highlight('h2', 'Pablo Destacado'),
    // Repetida con el feed: no se pinta dos veces.
    postJson(id: 'p0'),
  ];
  return api;
}

/// La app completa, ya con sesión iniciada como Ana (u-1).
Widget appHarness(
  FakeApiClient api, {
  FakeAuthGateway? auth,
  FakeRealtime? realtime,
  AppEnv? env,
  AppDatabase? db,
}) {
  final database = db ?? AppDatabase(NativeDatabase.memory());
  if (db == null) addTearDown(database.close);
  return ProviderScope(
    overrides: [
      apiClientProvider.overrideWithValue(api),
      authGatewayProvider.overrideWithValue(auth ?? FakeAuthGateway(currentUserId: 'u-1')),
      realtimeGatewayProvider.overrideWithValue(realtime ?? FakeRealtime()),
      appDatabaseProvider.overrideWithValue(database),
      idGeneratorProvider.overrideWithValue(FakeIds()),
      appEnvProvider.overrideWithValue(env ?? testEnv),
    ],
    child: Consumer(
      builder: (context, ref, _) => MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: IcexTheme.light(),
        routerConfig: ref.watch(appRouterProvider),
        builder: (_, child) => InAppAlertHost(child: child ?? const SizedBox.shrink()),
        locale: const Locale('es'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
      ),
    ),
  );
}

/// Entorno de los tests (sin teselas de red). [betaEnv]: beta abierta con email y contraseña.
const testEnv = AppEnv(
  supabaseUrl: 'http://x',
  supabaseAnonKey: 'k',
  oidcProvider: 'custom:icex-alumni',
  authRedirect: 'x://y',
  environment: 'test',
  mapTileUrl: '',
);

/// Orientador con IA encendido (`ORIENTADOR_IA=true`), la versión de pago.
const iaEnv = AppEnv(
  supabaseUrl: 'http://x',
  supabaseAnonKey: 'k',
  oidcProvider: 'custom:icex-alumni',
  authRedirect: 'x://y',
  environment: 'test',
  mapTileUrl: '',
  orientadorIa: true,
);
const betaEnv = AppEnv(
  supabaseUrl: 'http://x',
  supabaseAnonKey: 'k',
  oidcProvider: 'custom:icex-alumni',
  authRedirect: 'x://y',
  environment: 'staging',
  mapTileUrl: '',
  authMode: 'password',
  feedbackUrl: 'https://forms.example/beta',
  privacyUrl: 'https://example.org/privacidad',
);

/// Beta de invitados: sin autenticación (sesión anónima).
const guestEnv = AppEnv(
  supabaseUrl: 'http://x',
  supabaseAnonKey: 'k',
  oidcProvider: 'custom:icex-alumni',
  authRedirect: 'x://y',
  environment: 'beta',
  mapTileUrl: '',
  authMode: 'guest',
  feedbackUrl: 'https://forms.example/beta',
);

/// Bombea la app a [size] y [textScale] y espera a que carguen sesión y datos.
Future<void> pumpApp(
  WidgetTester t,
  Widget app, {
  Size size = Screens.phone,
  double textScale = 1,
  String? location,
}) async {
  // Tamaño físico = lógico (dpr 1): así MediaQuery y el layout ven la misma pantalla.
  t.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(() {
    t.platformDispatcher.clearTextScaleFactorTestValue();
    t.view.reset();
  });
  await t.pumpWidget(app);
  await settleData(t);
  if (location != null) await goTo(t, location);
}

/// Bombea frames suficientes para que se resuelvan las respuestas encadenadas (sesión →
/// perfil → datos) sin esperar a animaciones infinitas (esqueletos, indicadores).
Future<void> settleData(WidgetTester t, {int frames = 10}) async {
  for (var i = 0; i < frames; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

/// Navega dentro de la app real.
Future<void> goTo(WidgetTester t, String location) async {
  GoRouter.of(t.element(find.byType(Navigator).first)).go(location);
  await settleData(t);
}
