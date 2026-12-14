import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icex_atlas/core/auth/session_controller.dart';
import 'package:icex_atlas/core/db/app_database.dart';
import 'package:icex_atlas/core/errors/failure.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/core/utils/debouncer.dart';
import 'package:icex_atlas/features/games/application/games_controller.dart';
import 'package:icex_atlas/features/games/data/games_repository.dart';
import 'package:icex_atlas/features/games/domain/daily_games.dart';
import 'package:icex_atlas/features/messaging/data/realtime_gateway.dart';

import '../helpers/fakes.dart';
import 'fixtures.dart';

GameSubmission submission(
  String juego, {
  Duration elapsed = const Duration(seconds: 90),
  int? moves,
  int? hints,
  int? points,
  bool completed = true,
}) => GameSubmission(
  puzzleId: puzzleId(juego),
  kind: GameKind.parse(juego)!,
  answer: const {'x': 1},
  elapsed: elapsed,
  moves: moves,
  hints: hints,
  points: points,
  completed: completed,
);

Map<String, dynamic> outcome({int puntuacion = 150, int racha = 3, bool completado = true}) => {
  'completado': completado,
  'puntuacion': puntuacion,
  'nuevo': true,
  'racha': racha,
  'racha_max': racha,
  'posicion': 2,
  'participantes': 5,
};

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('Modelos', () {
    test('games_today: juegos, racha, ajustes, misiones y retos', () {
      final d = DailyGames.fromJson(
        todayJson(
          racha: 4,
          seguidos: 3,
          results: {
            'sedes': {'completado': true, 'tiempo_ms': 61000, 'puntuacion': 180},
          },
          retos: {
            'sudoku': [
              {'id': 'r1', 'de': cardJson(id: 'u-2', nombre: 'Javier Martín')},
            ],
          },
        ),
      );
      expect(d.games, hasLength(6));
      expect(d.completed, 1);
      expect(d.racha, 4);
      expect(d.byKind(GameKind.sedes)!.played, isTrue);
      expect(d.byKind(GameKind.sedes)!.myResult!.tiempo, const Duration(seconds: 61));
      expect(d.byKind(GameKind.sedes)!.boardSize, 9);
      expect(d.byKind(GameKind.sedes)!.followedPlayed, 3);
      expect(d.pendingChallenges.single.from.nombre, 'Javier Martín');
      expect(d.missions.first.ratio, closeTo(1 / 3, 0.001));
      expect(d.missions.last.completada, isTrue);
      expect(d.settings.showOnHome, isTrue);
      expect(d.offline, isFalse);
    });

    test('ida y vuelta por JSON (caché sin conexión)', () {
      final d = DailyGames.fromJson(
        todayJson(
          results: {
            'mercado': {'completado': true, 'tiempo_ms': 1, 'puntuacion': 160, 'pistas': 3},
          },
        ),
      );
      final back = DailyGames.fromJson(d.toJson(), offline: true);
      expect(back.offline, isTrue);
      expect(back.games.map((g) => g.id), d.games.map((g) => g.id));
      expect(back.byKind(GameKind.mercado)!.myResult!.pistas, 3);
      expect(back.missions.length, d.missions.length);
      expect(back.settings.toJson(), d.settings.toJson());
    });

    test('un juego que esta versión no conoce se omite', () {
      final j = todayJson();
      (j['juegos'] as List).add(<String, dynamic>{
        ...(j['juegos'] as List).first as Map<String, dynamic>,
        'juego': 'ajedrez',
      });
      expect(DailyGames.fromJson(j).games, hasLength(6));
    });

    test('replace, copyWith y withResult', () {
      final d = DailyGames.fromJson(todayJson());
      final g = d.byKind(GameKind.memoria)!;
      const r = GameResult(completado: true, tiempoMs: 5, puntuacion: 190, movimientos: 9);
      final next = d.replace(g.withResult(r, solucion: const {'ok': true}));
      expect(next.byKind(GameKind.memoria)!.myResult!.movimientos, 9);
      expect(next.byKind(GameKind.memoria)!.solucion, {'ok': true});
      expect(next.completed, 1);
      final c = next.copyWith(racha: 9, settings: const GameSettings(showOnHome: false));
      expect(c.racha, 9);
      expect(c.settings.showOnHome, isFalse);
      expect(c.games, next.games);
    });

    test('GameKind: códigos, repetibles y con reloj', () {
      expect(GameKind.parse('crucigrama'), GameKind.crucigrama);
      expect(GameKind.parse('x'), isNull);
      expect(GameKind.parse(null), isNull);
      expect(GameKind.values.where((k) => k.replayable), [GameKind.memoria, GameKind.serpiente]);
      expect(GameKind.serpiente.timed, isFalse);
      expect(GameKind.sudoku.timed, isTrue);
    });

    test('envío, resultado y ranking desde/hacia JSON', () {
      final s = submission('serpiente', points: 12, completed: false);
      final back = GameSubmission.fromJson(s.toJson());
      expect(back.kind, GameKind.serpiente);
      expect(back.points, 12);
      expect(back.completed, isFalse);
      expect(back.elapsed, s.elapsed);
      final r = GameResult.fromJson(
        const GameResult(completado: true, tiempoMs: 3, puntuacion: 1, pending: true).toJson(),
      );
      expect(r.pending, isTrue);
      final o = SubmitOutcome.fromJson({
        ...outcome(),
        'solucion': {'answers': <String>[]},
      });
      expect(o.posicion, 2);
      expect(o.solucion, isNotNull);
      final e = LeaderboardEntry.fromJson({
        'posicion': 1,
        'puntuacion': 300,
        'tiempo_ms': 1000,
        'juegos': 2,
        'racha': 5,
        'yo': true,
        'perfil': cardJson(),
      });
      expect(e.yo, isTrue);
      expect(e.racha, 5);
      final st = GameSettings.fromJson(const {'mostrar_misiones': false});
      expect(st.showMissions, isFalse);
      expect(st.copyWith(showInRanking: false).toJson()['mostrar_en_ranking'], isFalse);
    });

    test('la puntuación local coincide con la del servidor (games.score)', () {
      int score(String j, GameSubmission s) => localScore(GameKind.parse(j)!, contenido(j), s);
      expect(score('sedes', submission('sedes', elapsed: const Duration(seconds: 30))), 190);
      expect(score('sedes', submission('sedes', elapsed: const Duration(hours: 1))), 100);
      expect(score('sudoku', submission('sudoku')), 190);
      expect(score('crucigrama', submission('crucigrama', elapsed: Duration.zero)), 200);
      expect(score('mercado', submission('mercado', hints: 1)), 180);
      expect(score('mercado', submission('mercado', hints: 5)), 100);
      expect(score('mercado', submission('mercado', hints: 5, completed: false)), 0);
      expect(score('memoria', submission('memoria', moves: 12)), 200);
      expect(score('memoria', submission('memoria', moves: 22)), 150);
      expect(score('serpiente', submission('serpiente', points: 7, completed: false)), 35);
      expect(score('serpiente', submission('serpiente', points: 99)), 200);
    });

    test('compartir: sin desvelar la solución', () {
      const r = GameResult(completado: true, tiempoMs: 83000, puntuacion: 172, pistas: 3);
      final mercado = shareText(
        title: '¿Qué mercado es?',
        numero: 12,
        result: r,
        kind: GameKind.mercado,
        racha: 4,
      );
      expect(mercado, contains('#12'));
      expect(mercado, contains('🟥🟥🟩 (3/5)'));
      expect(mercado, contains('4 días seguidos'));
      expect(mercado, isNot(contains(solucion('mercado')['nombre'] as String)));
      expect(
        shareText(
          title: 'Mercado',
          numero: 1,
          result: const GameResult(completado: false, tiempoMs: 0, puntuacion: 0),
          kind: GameKind.mercado,
        ),
        contains('(x/5)'),
      );
      expect(
        shareText(title: 'Sudoku', numero: 1, result: r, kind: GameKind.sudoku),
        contains('⏱ 1:23'),
      );
      expect(
        shareText(
          title: 'Memoria',
          numero: 1,
          result: const GameResult(completado: true, tiempoMs: 0, puntuacion: 0, movimientos: 11),
          kind: GameKind.memoria,
        ),
        contains('11 movimientos'),
      );
      expect(
        shareText(
          title: 'Serpiente',
          numero: 1,
          result: const GameResult(completado: true, tiempoMs: 0, puntuacion: 0, puntos: 14),
          kind: GameKind.serpiente,
        ),
        contains('14 piezas'),
      );
    });
  });

  group('GamesRepository', () {
    late FakeApiClient api;
    late AppDatabase db;
    late GamesRepository repo;

    setUp(() {
      api = FakeApiClient({
        'games_today': (_) => todayJson(),
        'games_submit': (_) => outcome(),
        'games_leaderboard': (_) => {
          'items': [
            {'posicion': 1, 'puntuacion': 10, 'perfil': cardJson()},
          ],
        },
        'games_challenge': (_) => 2,
        'games_update_settings': (p) => p['p_settings'],
      });
      db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      repo = GamesRepository(api, db);
    });

    test('today guarda una copia para jugar sin conexión', () async {
      expect(await repo.cachedToday(), isNull);
      final d = await repo.today();
      final cached = await repo.cachedToday();
      expect(cached!.offline, isTrue);
      expect(cached.games.map((g) => g.id), d.games.map((g) => g.id));
      await repo.cacheToday(d.copyWith(racha: 7));
      expect((await repo.cachedToday())!.racha, 7);
    });

    test('submit manda las piezas de la serpiente dentro de la respuesta', () async {
      final out = await repo.submit(submission('serpiente', points: 9, moves: 40));
      expect(out.racha, 3);
      final p = api.last('games_submit').params;
      expect(p['p_puzzle'], puzzleId('serpiente'));
      expect(p['p_respuesta'], {'x': 1, 'puntos': 9});
      expect(p['p_tiempo_ms'], 90000);
      expect(p['p_movimientos'], 40);
      await repo.submit(submission('sedes'));
      expect(api.last('games_submit').params['p_respuesta'], {'x': 1});
    });

    test('ranking, retos y ajustes', () async {
      final l = await repo.leaderboard(period: LeaderboardPeriod.semana, kind: GameKind.sudoku);
      expect(l.single.posicion, 1);
      expect(api.last('games_leaderboard').params, {'p_juego': 'sudoku', 'p_periodo': 'semana'});
      await repo.leaderboard(period: LeaderboardPeriod.hoy);
      expect(api.last('games_leaderboard').params['p_juego'], isNull);
      expect(await repo.challenge('p1', ['u-2', 'u-3']), 2);
      expect(api.last('games_challenge').params['p_to'], ['u-2', 'u-3']);
      final s = await repo.updateSettings(const GameSettings(showMissions: false));
      expect(s.showMissions, isFalse);
    });

    test('partida a medias y resultados pendientes en el dispositivo', () async {
      expect(await repo.progress('p1'), isNull);
      await repo.saveProgress('p1', {
        'board': {'a': 1},
      });
      expect((await repo.progress('p1'))!['board'], {'a': 1});
      await repo.clearProgress('p1');
      expect(await repo.progress('p1'), isNull);

      await repo.savePending(submission('sedes'));
      await repo.savePending(submission('sudoku'));
      expect(
        (await repo.pending()).map((s) => s.kind),
        containsAll([GameKind.sedes, GameKind.sudoku]),
      );
      await repo.clearPending(puzzleId('sedes'));
      expect((await repo.pending()).single.kind, GameKind.sudoku);
    });
  });

  group('GamesController', () {
    ProviderContainer container(FakeApiClient api, {AppDatabase? db, FakeRealtime? realtime}) {
      final c = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(api),
          authGatewayProvider.overrideWithValue(FakeAuthGateway(currentUserId: 'u-1')),
          realtimeGatewayProvider.overrideWithValue(realtime ?? FakeRealtime()),
          appDatabaseProvider.overrideWithValue(db ?? AppDatabase(NativeDatabase.memory())),
          idGeneratorProvider.overrideWithValue(FakeIds()),
        ],
      );
      addTearDown(c.dispose);
      c.read(sessionControllerProvider);
      return c;
    }

    Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 20));

    test('sin sesión no pide nada', () async {
      final api = FakeApiClient();
      final c = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(api),
          authGatewayProvider.overrideWithValue(FakeAuthGateway()),
          realtimeGatewayProvider.overrideWithValue(FakeRealtime()),
          appDatabaseProvider.overrideWithValue(AppDatabase(NativeDatabase.memory())),
        ],
      );
      addTearDown(c.dispose);
      final d = await c.read(gamesControllerProvider.future);
      expect(d.games, isEmpty);
      expect(api.calls, isEmpty);
    });

    test('carga el día; sin red usa la copia guardada', () async {
      var offline = false;
      final api = FakeApiClient({
        'me': (_) => meJson(),
        'games_today': (_) => offline ? throw const NetworkFailure() : todayJson(racha: 2),
      });
      final db = AppDatabase(NativeDatabase.memory());
      final c = container(api, db: db);
      await settle();
      expect((await c.read(gamesControllerProvider.future)).racha, 2);
      offline = true;
      c.invalidate(gamesControllerProvider);
      final d = await c.read(gamesControllerProvider.future);
      expect(d.offline, isTrue);
      expect(d.racha, 2);
    });

    test('sin red y sin copia, el error llega a la interfaz', () async {
      final api = FakeApiClient({
        'me': (_) => meJson(),
        'games_today': failWith(const NetworkFailure()),
      });
      final c = container(api);
      await settle();
      c.listen(gamesControllerProvider, (_, _) {});
      await settle();
      expect(c.read(gamesControllerProvider).error, isA<NetworkFailure>());
    });

    test('al volver la red se envían los resultados pendientes', () async {
      final db = AppDatabase(NativeDatabase.memory());
      final repo = GamesRepository(FakeApiClient(), db);
      await repo.savePending(submission('sedes'));
      await repo.savePending(submission('sudoku'));
      final api = FakeApiClient({
        'me': (_) => meJson(),
        'games_today': (_) => todayJson(),
        'games_submit': (p) => p['p_puzzle'] == puzzleId('sudoku')
            ? throw const ValidationFailure('caducado')
            : outcome(),
      });
      final c = container(api, db: db);
      await settle();
      await c.read(gamesControllerProvider.future);
      expect(api.calls.where((x) => x.name == 'games_submit'), hasLength(2));
      expect(await repo.pending(), isEmpty, reason: 'el rechazado también se descarta');
    });

    test('si la red falla al enviar pendientes, se guardan para otra vez', () async {
      final db = AppDatabase(NativeDatabase.memory());
      final repo = GamesRepository(FakeApiClient(), db);
      await repo.savePending(submission('sedes'));
      final api = FakeApiClient({
        'me': (_) => meJson(),
        'games_today': (_) => todayJson(),
        'games_submit': failWith(const NetworkFailure()),
      });
      final c = container(api, db: db);
      await settle();
      await c.read(gamesControllerProvider.future);
      expect(await repo.pending(), hasLength(1));
    });

    test('enviar actualiza el juego y la racha al instante', () async {
      final api = FakeApiClient({
        'me': (_) => meJson(),
        'games_today': (_) => todayJson(),
        'games_submit': (_) => outcome(puntuacion: 175, racha: 5),
      });
      final c = container(api);
      await settle();
      await c.read(gamesControllerProvider.future);
      final out = await c
          .read(gamesControllerProvider.notifier)
          .submit(submission('sedes', elapsed: const Duration(seconds: 75)));
      expect(out.puntuacion, 175);
      final d = c.read(gamesControllerProvider).value!;
      expect(d.byKind(GameKind.sedes)!.myResult!.puntuacion, 175);
      expect(d.byKind(GameKind.sedes)!.myResult!.tiempoMs, 75000);
      expect(d.racha, 5);
    });

    test('en los repetibles se conserva la mejor partida', () async {
      var score = 190;
      final api = FakeApiClient({
        'me': (_) => meJson(),
        'games_today': (_) => todayJson(),
        'games_submit': (_) => outcome(puntuacion: score),
      });
      final c = container(api);
      await settle();
      await c.read(gamesControllerProvider.future);
      final n = c.read(gamesControllerProvider.notifier);
      await n.submit(submission('memoria', moves: 10));
      score = 190; // el servidor guarda la mejor; esta partida fue peor
      await n.submit(submission('memoria', moves: 30));
      final r = c.read(gamesControllerProvider).value!.byKind(GameKind.memoria)!.myResult!;
      expect(r.movimientos, 10);
      expect(r.partidas, 2);
    });

    test('sin red el resultado queda pendiente con la puntuación local', () async {
      final db = AppDatabase(NativeDatabase.memory());
      final api = FakeApiClient({
        'me': (_) => meJson(),
        'games_today': (_) => todayJson(),
        'games_submit': failWith(const NetworkFailure()),
      });
      final c = container(api, db: db);
      await settle();
      await c.read(gamesControllerProvider.future);
      final out = await c
          .read(gamesControllerProvider.notifier)
          .submit(submission('mercado', hints: 2));
      expect(out.pending, isTrue);
      expect(out.puntuacion, 160);
      final r = c.read(gamesControllerProvider).value!.byKind(GameKind.mercado)!.myResult!;
      expect(r.pending, isTrue);
      expect(await GamesRepository(api, db).pending(), hasLength(1));
    });

    test('ajustes: cambio inmediato y vuelta atrás si falla', () async {
      var fail = false;
      final api = FakeApiClient({
        'me': (_) => meJson(),
        'games_today': (_) => todayJson(),
        'games_update_settings': (p) => fail ? throw const NetworkFailure() : p['p_settings'],
      });
      final c = container(api);
      await settle();
      await c.read(gamesControllerProvider.future);
      final n = c.read(gamesControllerProvider.notifier);
      await n.updateSettings(const GameSettings(showMissions: false));
      var d = c.read(gamesControllerProvider).value!;
      expect(d.settings.showMissions, isFalse);
      expect(d.missions, isEmpty);
      fail = true;
      await expectLater(
        n.updateSettings(const GameSettings(showMissions: false, showOnHome: false)),
        throwsA(isA<NetworkFailure>()),
      );
      d = c.read(gamesControllerProvider).value!;
      expect(d.settings.showOnHome, isTrue);
      fail = false;
      await n.updateSettings(const GameSettings());
      await settle();
      expect(c.read(gamesControllerProvider).value!.missions, isNotEmpty);
    });

    test('retos y ranking pasan por el repositorio', () async {
      final api = FakeApiClient({
        'me': (_) => meJson(),
        'games_today': (_) => todayJson(),
        'games_challenge': (_) => 1,
        'games_leaderboard': (_) => {'items': <Object>[]},
      });
      final c = container(api);
      await settle();
      expect(await c.read(gamesControllerProvider.notifier).challenge('p', ['u-2']), 1);
      final l = await c.read(gamesLeaderboardProvider(null, LeaderboardPeriod.hoy).future);
      expect(l, isEmpty);
      unawaited(c.read(gamesControllerProvider.notifier).refresh());
      await settle();
    });

    test('el ranking se recarga al momento cuando alguien de tu red juega', () async {
      final api = FakeApiClient({
        'me': (_) => meJson(),

        'games_leaderboard': (_) => {'items': <Object>[]},
      });
      final rt = FakeRealtime();
      final c = container(api, realtime: rt);
      int loads() => api.calls.where((x) => x.name == 'games_leaderboard').length;
      final general = c.listen(gamesLeaderboardProvider(null, LeaderboardPeriod.hoy), (_, _) {});
      final sedes = c.listen(
        gamesLeaderboardProvider(GameKind.sedes, LeaderboardPeriod.hoy),
        (_, _) {},
      );
      addTearDown(general.close);
      addTearDown(sedes.close);
      await settle();
      final base = loads();

      final user = rt.users['u-1']!..add(const UserEvent(UserEvent.games, {'juego': 'sudoku'}));
      await Future<void>.delayed(realtimeBurstWindow + const Duration(milliseconds: 50));
      expect(loads(), base + 1, reason: 'solo el general: el de sedes no cambia por un sudoku');

      user.add(const UserEvent(UserEvent.games, {'juego': 'sedes'}));
      await Future<void>.delayed(realtimeBurstWindow + const Duration(milliseconds: 50));
      expect(loads(), base + 3, reason: 'un resultado de sedes cambia el general y el de sedes');

      user.add(const UserEvent('message', {'conversation_id': 'c'}));
      await Future<void>.delayed(realtimeBurstWindow + const Duration(milliseconds: 50));
      expect(loads(), base + 3, reason: 'un mensaje no recarga el ranking');
    });
  });
}
