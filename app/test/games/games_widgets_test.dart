import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icex_atlas/core/errors/failure.dart';
import 'package:icex_atlas/features/games/domain/daily_games.dart';
import 'package:icex_atlas/features/games/domain/engines/sedes.dart';
import 'package:icex_atlas/features/games/presentation/games_home_card.dart';
import 'package:icex_atlas/features/messaging/data/realtime_gateway.dart';

import '../helpers/app_harness.dart';
import '../helpers/fakes.dart';
import 'fixtures.dart';

FakeApiClient gamesApi({
  Map<String, dynamic>? today,
  List<Map<String, dynamic>>? ranking,
  Object? Function(Map<String, dynamic>)? submit,
}) {
  final api = fullDemoApi();
  api.responders.addAll({
    'games_today': (_) => today ?? todayJson(racha: 3, seguidos: 2),
    'games_leaderboard': (_) => {
      'items':
          ranking ??
          [
            {
              'posicion': 1,
              'puntuacion': 380,
              'racha': 4,
              'perfil': cardJson(id: 'u-2', nombre: 'Javier Martín'),
            },
            {'posicion': 2, 'puntuacion': 190, 'yo': true, 'perfil': cardJson()},
          ],
    },
    'games_update_settings': (p) => p['p_settings'],
    'games_submit': submit ?? (_) => {'completado': true, 'puntuacion': 170, 'racha': 4},
    'games_challenge': (_) => 1,
  });
  return api;
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('portada: racha, juegos con su red, misiones discretas y ranking', (t) async {
    final api = gamesApi(
      today: todayJson(
        racha: 3,
        seguidos: 2,
        retos: {
          'sudoku': [
            {'id': 'r1', 'de': cardJson(id: 'u-2', nombre: 'Javier Martín')},
          ],
        },
      ),
    );
    await pumpApp(t, appHarness(api), location: '/pasatiempos');
    expect(find.text('3 días seguidos'), findsOneWidget);
    expect(find.text('Sedes'), findsWidgets);
    expect(find.text('Javier Martín te reta en Sudoku'), findsOneWidget);
    expect(find.text('2 personas de tu red han jugado'), findsWidgets);
    expect(find.text('Internacionalización'), findsWidgets);
    await t.scrollUntilVisible(find.text('Misiones de la semana'), 300);
    expect(find.textContaining('Nunca te enviaremos avisos'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Ranking de tu red'), 300);
    await t.scrollUntilVisible(find.text('Tú'), 300);
    expect(find.text('380 pts'), findsOneWidget);
    expect(find.text('Javier Martín'), findsOneWidget);
  });

  testWidgets('ajustes: ocultar las misiones', (t) async {
    final api = gamesApi();
    await pumpApp(t, appHarness(api), location: '/pasatiempos');
    await t.tap(find.byTooltip('Ajustes de pasatiempos'));
    await settleData(t);
    await t.tap(find.text('Mostrar misiones semanales'));
    await settleData(t);
    expect(
      (api.last('games_update_settings').params['p_settings'] as Map)['mostrar_misiones'],
      isFalse,
    );
    await t.tapAt(const Offset(10, 10));
    await settleData(t);
    expect(find.text('Misiones de la semana'), findsNothing);
  });

  testWidgets('Inicio: tira de pasatiempos tras la primera publicación y se puede ocultar', (
    t,
  ) async {
    final api = gamesApi();
    await pumpApp(t, appHarness(api));
    await t.scrollUntilVisible(
      find.text('Pasatiempos de hoy'),
      300,
      scrollable: find
          .descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable))
          .first,
    );
    expect(find.text('Pasatiempos de hoy'), findsOneWidget);
    expect(find.textContaining('0 de 6 hechos'), findsOneWidget);
    final menu = find.descendant(
      of: find.byType(GamesHomeCard),
      matching: find.byIcon(Icons.more_horiz_rounded),
    );
    await t.ensureVisible(menu);
    await settleData(t);
    await t.tap(menu);
    await settleData(t);
    await t.tap(find.text('Ocultar de Inicio'));
    await settleData(t);
    expect(find.text('Pasatiempos de hoy'), findsNothing);
    expect(
      (api.last('games_update_settings').params['p_settings'] as Map)['mostrar_en_inicio'],
      isFalse,
    );
  });

  testWidgets('Inicio sin pasatiempos (sin red) sigue igual', (t) async {
    final api = fullDemoApi();
    await pumpApp(t, appHarness(api));
    expect(find.text('Pasatiempos de hoy'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('el icono de la barra abre Pasatiempos', (t) async {
    await pumpApp(t, appHarness(gamesApi()));
    await t.tap(find.byTooltip('Pasatiempos'));
    await settleData(t);
    expect(find.text('Ranking de tu red'), findsNothing);
    expect(find.text('Sudoku'), findsWidgets);
  });

  for (final kind in GameKind.values) {
    testWidgets('se abre ${kind.code} sin errores', (t) async {
      await pumpApp(t, appHarness(gamesApi()), location: '/pasatiempos/${kind.code}');
      expect(t.takeException(), isNull);
      // La primera vez se explican las reglas; luego quedan a mano en el botón de ayuda.
      expect(find.text('Entendido'), findsOneWidget);
      await dismissHelp(t);
      expect(find.text('Entendido'), findsNothing);
      expect(find.byTooltip('Cómo se juega'), findsOneWidget);
    });
  }

  testWidgets('Sedes: colocar la solución envía el resultado y celebra', (t) async {
    final api = gamesApi();
    await pumpApp(t, appHarness(api), location: '/pasatiempos/sedes');
    await dismissHelp(t);
    final board = SedesBoard.fromJson(contenido('sedes'));
    final queens = (solucion('sedes')['queens'] as List).cast<int>();
    for (var r = 0; r < queens.length; r++) {
      final i = board.index(r, queens[r]);
      final label = find.bySemanticsLabel(
        RegExp('^Fila ${r + 1}, columna ${queens[r] + 1}, región ${board.regionAt(i) + 1},'),
      );
      await t.tap(label);
      await t.pump();
      await t.tap(label);
      await t.pump();
    }
    await settleData(t, frames: 20);
    final p = api.last('games_submit').params;
    expect(p['p_respuesta'], {'queens': queens});
    expect(find.text('¡Resuelto!'), findsOneWidget);
  });

  testWidgets('Sedes de otro día: el servidor lo rechaza, se cargan los de hoy y se puede reenviar', (
    t,
  ) async {
    var rejected = false;
    final api = gamesApi(
      submit: (_) {
        if (!rejected) {
          rejected = true;
          throw const ValidationFailure('Este pasatiempo ya no admite resultados');
        }
        return {'completado': true, 'puntuacion': 170, 'racha': 4};
      },
    );
    await pumpApp(t, appHarness(api), location: '/pasatiempos/sedes');
    await dismissHelp(t);
    final board = SedesBoard.fromJson(contenido('sedes'));
    final queens = (solucion('sedes')['queens'] as List).cast<int>();
    Finder cell(int r) => find.bySemanticsLabel(
      RegExp(
        '^Fila ${r + 1}, columna ${queens[r] + 1}, región ${board.regionAt(board.index(r, queens[r])) + 1},',
      ),
    );
    for (var r = 0; r < queens.length; r++) {
      await t.tap(cell(r));
      await t.pump();
      await t.tap(cell(r));
      await t.pump();
    }
    await settleData(t, frames: 20);
    final todayCalls = api.calls.where((c) => c.name == 'games_today').length;
    expect(find.text('Este pasatiempo era de otro día. Ya tienes los de hoy.'), findsOneWidget);
    expect(todayCalls, greaterThanOrEqualTo(2), reason: 'recarga los de hoy');
    // La partida sigue abierta: quitar y volver a poner la última sede reenvía.
    final lastRow = queens.length - 1;
    await t.tap(cell(lastRow));
    await t.pump();
    await t.tap(cell(lastRow));
    await t.pump();
    await t.tap(cell(lastRow));
    await t.pump();
    await settleData(t, frames: 20);
    expect(api.calls.where((c) => c.name == 'games_submit'), hasLength(2));
    expect(find.text('¡Resuelto!'), findsOneWidget);
  });

  testWidgets('¿Qué mercado es?: un fallo desvela otra pista y el acierto termina', (t) async {
    final api = gamesApi();
    await pumpApp(t, appHarness(api), location: '/pasatiempos/mercado');
    await dismissHelp(t);
    final nombre = solucion('mercado')['nombre'] as String;
    final wrong = (contenido('mercado')['opciones'] as List).cast<String>().firstWhere(
      (o) => o != nombre,
    );
    await t.enterText(find.byType(TextField), wrong);
    await t.tap(find.byTooltip('Probar'));
    await settleData(t);
    expect(find.text('Te quedan 4 intentos'), findsOneWidget);
    await t.enterText(find.byType(TextField), nombre);
    await t.tap(find.byTooltip('Probar'));
    await settleData(t, frames: 20);
    expect(api.last('games_submit').params['p_respuesta'], {
      'intentos': [wrong, nombre],
    });
  });

  testWidgets('un juego ya hecho muestra el resultado y no se puede repetir', (t) async {
    final api = gamesApi(
      today: todayJson(
        results: {
          'sudoku': {'completado': true, 'tiempo_ms': 125000, 'puntuacion': 186},
        },
      ),
    );
    await pumpApp(t, appHarness(api), location: '/pasatiempos');
    expect(find.text('2:05'), findsOneWidget);
    await goTo(t, '/pasatiempos/sudoku');
    expect(find.textContaining('186'), findsWidgets);
  });

  testWidgets('ranking: hoy/semana y filtro por juego', (t) async {
    final api = gamesApi();
    await pumpApp(t, appHarness(api), location: '/pasatiempos/ranking');
    expect(find.text('Javier Martín'), findsOneWidget);
    expect(find.text('380 pts'), findsOneWidget);
    await t.tap(find.text('Esta semana'));
    await settleData(t);
    expect(api.last('games_leaderboard').params['p_periodo'], 'semana');
    await t.tap(find.widgetWithText(ChoiceChip, 'Sudoku'));
    await settleData(t);
    expect(api.last('games_leaderboard').params['p_juego'], 'sudoku');
  });

  testWidgets('ranking vacío invita a esperar a tu red', (t) async {
    final api = gamesApi(
      ranking: [
        {'posicion': 1, 'puntuacion': 0, 'yo': true, 'perfil': cardJson()},
      ],
    );
    await pumpApp(t, appHarness(api), location: '/pasatiempos/ranking');
    expect(find.textContaining('Cuando las personas que sigues jueguen'), findsOneWidget);
  });

  group('Avisos dentro de la app', () {
    testWidgets('un mensaje nuevo avisa arriba y al tocarlo abre el chat', (t) async {
      final rt = FakeRealtime();
      await pumpApp(t, appHarness(gamesApi(), realtime: rt));
      rt.users['u-1']!.add(
        const UserEvent('message', {
          'conversation_id': 'c0',
          'message_id': 'm9',
          'nombre': 'Javier',
          'preview': '¿Comemos el jueves?',
        }),
      );
      await settleData(t);
      expect(find.text('Javier te ha escrito'), findsOneWidget);
      expect(find.text('¿Comemos el jueves?'), findsOneWidget);
      await t.tap(find.text('Javier te ha escrito'));
      await settleData(t);
      expect(find.text('Javier te ha escrito'), findsNothing);
    });

    testWidgets('en la propia conversación no se avisa', (t) async {
      final rt = FakeRealtime();
      await pumpApp(t, appHarness(gamesApi(), realtime: rt), location: '/mensajes/c0');
      rt.users['u-1']!.add(
        const UserEvent('message', {'conversation_id': 'c0', 'message_id': 'm9', 'nombre': 'J'}),
      );
      await settleData(t);
      expect(find.text('J te ha escrito'), findsNothing);
    });

    testWidgets('una interacción (reto) avisa con su texto y se va sola', (t) async {
      final rt = FakeRealtime();
      final api = gamesApi();
      api.responders['get_notification'] = (_) => {
        'id': 'n7',
        'tipo': 'reto',
        'total': 1,
        'created_at': DateTime.now().toIso8601String(),
        'actores': [cardJson(id: 'u-2', nombre: 'Javier Martín')],
        'payload': {'juego': 'sudoku', 'route': '/pasatiempos/sudoku'},
      };
      await pumpApp(t, appHarness(api, realtime: rt));
      rt.users['u-1']!.add(const UserEvent('notification', {'notification_id': 'n7'}));
      await settleData(t);
      expect(find.text('Javier Martín te reta en Sudoku'), findsOneWidget);
      // Repetido: no vuelve a salir.
      await t.pump(const Duration(seconds: 6));
      await settleData(t);
      expect(find.text('Javier Martín te reta en Sudoku'), findsNothing);
      rt.users['u-1']!.add(const UserEvent('notification', {'notification_id': 'n7'}));
      await settleData(t);
      expect(find.text('Javier Martín te reta en Sudoku'), findsNothing);
    });
  });
}

/// Cierra las instrucciones que salen la primera vez que se abre un juego.
Future<void> dismissHelp(WidgetTester t) async {
  await t.tap(find.text('Entendido'));
  await settleData(t);
}
