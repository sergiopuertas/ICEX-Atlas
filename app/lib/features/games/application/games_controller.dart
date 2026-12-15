import 'dart:async';

import 'package:icex_atlas/core/auth/session_controller.dart';
import 'package:icex_atlas/core/errors/failure.dart';
import 'package:icex_atlas/core/lifecycle/app_foreground.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/core/utils/debouncer.dart';
import 'package:icex_atlas/core/utils/madrid_day.dart';
import 'package:icex_atlas/features/games/domain/daily_games.dart';
import 'package:icex_atlas/features/messaging/data/realtime_gateway.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'games_controller.g.dart';

/// Pasatiempos de hoy. Vive toda la sesión (la tarjeta de Inicio y la sección comparten
/// una sola carga) y funciona sin conexión: muestra lo último guardado y deja pendientes
/// los resultados, que se envían en cuanto vuelve la red.
///
/// Se pone al día solo: al volver a la app y a medianoche de Madrid (el día del servidor).
/// Antes la carga era única y, con la app abierta en segundo plano, seguían los juegos de
/// días anteriores hasta tocar «actualizar» (y el servidor ya no aceptaba sus resultados).
@Riverpod(keepAlive: true)
class GamesController extends _$GamesController {
  Timer? _midnight;

  @override
  Future<DailyGames> build() async {
    ref.onDispose(() => _midnight?.cancel());
    if (ref.watch(sessionUserIdProvider) == null) {
      return const DailyGames(fecha: '', games: []);
    }
    // Al volver cambian también el ranking, las misiones y quién ha jugado: siempre se recarga.
    ref.listen(appForegroundProvider, (_, _) => unawaited(refresh()));
    _scheduleMidnight();
    final repo = ref.read(gamesRepositoryProvider);
    await _flushPending();
    try {
      return await repo.today();
    } on NetworkFailure {
      final cached = await repo.cachedToday();
      if (cached != null) return cached;
      rethrow;
    }
  }

  Future<void> refresh() async {
    try {
      await _flushPending();
      final fresh = await ref.read(gamesRepositoryProvider).today();
      if (ref.mounted) state = AsyncData(fresh);
    } on Object {
      // conservar lo que hay
    }
  }

  /// Recarga si lo que hay es de otro día de Madrid.
  Future<void> refreshIfStale({DateTime? now}) async {
    final current = state.value;
    if (current == null || current.fecha != madridDate(now ?? DateTime.now())) await refresh();
  }

  void _scheduleMidnight() {
    _midnight?.cancel();
    final now = DateTime.now().toUtc();
    // Unos segundos de margen: el cron crea los del día a las 00:00 y games_today los crea
    // si faltan, pero así no se pide justo en el cambio.
    final wait = nextMadridMidnight(now).difference(now) + const Duration(seconds: 20);
    _midnight = Timer(wait, () {
      if (!ref.mounted) return;
      unawaited(refreshIfStale());
      _scheduleMidnight();
    });
  }

  /// Envía los resultados que se terminaron sin conexión. Los que el servidor rechaza
  /// (p. ej. de hace más de un día) se descartan: no se pueden recuperar.
  Future<void> _flushPending() async {
    final repo = ref.read(gamesRepositoryProvider);
    for (final s in await repo.pending()) {
      try {
        await repo.submit(s);
        await repo.clearPending(s.puzzleId);
      } on NetworkFailure {
        return;
      } on AppFailure {
        await repo.clearPending(s.puzzleId);
      }
    }
  }

  /// Envía el resultado de una partida y actualiza el estado al instante.
  Future<SubmitOutcome> submit(GameSubmission s) async {
    final repo = ref.read(gamesRepositoryProvider);
    final current = state.value;
    final game = current?.games.where((g) => g.id == s.puzzleId).firstOrNull;
    try {
      final out = await repo.submit(s);
      // El tablero final se conserva para verlo resuelto; en Memoria y Serpiente cada
      // partida empieza de cero.
      if (s.kind.replayable) await repo.clearProgress(s.puzzleId);
      if (ref.mounted && current != null && game != null) {
        final prev = game.myResult;
        final best = prev != null && s.kind.replayable && prev.puntuacion >= out.puntuacion;
        final result = GameResult(
          completado: out.completado,
          tiempoMs: best ? prev.tiempoMs : s.elapsed.inMilliseconds,
          puntuacion: out.puntuacion,
          movimientos: best ? prev.movimientos : s.moves,
          pistas: s.hints,
          puntos: best ? prev.puntos : s.points,
          partidas: (prev?.partidas ?? 0) + 1,
        );
        final next = current
            .replace(game.withResult(result, solucion: out.solucion))
            .copyWith(racha: out.racha, rachaMax: out.rachaMax);
        state = AsyncData(next);
        unawaited(repo.cacheToday(next));
        // Misiones y «quién ha jugado» cambian en el servidor: recarga discreta.
        unawaited(refresh());
        ref.invalidate(gamesLeaderboardProvider);
      }
      return out;
    } on NetworkFailure {
      await repo.savePending(s);
      final score = game == null ? 0 : localScore(game.kind, game.contenido, s);
      if (ref.mounted && current != null && game != null) {
        final result = GameResult(
          completado: s.completed,
          tiempoMs: s.elapsed.inMilliseconds,
          puntuacion: score,
          movimientos: s.moves,
          pistas: s.hints,
          puntos: s.points,
          pending: true,
        );
        final next = current.replace(game.withResult(result));
        state = AsyncData(next);
        unawaited(repo.cacheToday(next));
      }
      return SubmitOutcome(completado: s.completed, puntuacion: score, pending: true);
    }
  }

  Future<int> challenge(String puzzleId, List<String> userIds) =>
      ref.read(gamesRepositoryProvider).challenge(puzzleId, userIds);

  Future<void> updateSettings(GameSettings settings) async {
    final current = state.value;
    if (current != null) state = AsyncData(current.copyWith(settings: settings));
    try {
      final saved = await ref.read(gamesRepositoryProvider).updateSettings(settings);
      final now = state.value;
      if (ref.mounted && now != null) {
        state = AsyncData(
          now.copyWith(settings: saved, missions: saved.showMissions ? null : const []),
        );
        if (saved.showMissions && now.missions.isEmpty) unawaited(refresh());
      }
    } on Object {
      if (ref.mounted && current != null) state = AsyncData(current);
      rethrow;
    }
  }
}

/// Ranking de tu red (a quien sigues, quien te sigue y tú). Se actualiza al momento: el
/// servidor avisa por el canal personal cada vez que alguien de tu red mejora un resultado.
@riverpod
Future<List<LeaderboardEntry>> gamesLeaderboard(Ref ref, GameKind? kind, LeaderboardPeriod period) {
  final userId = ref.watch(sessionUserIdProvider);
  if (userId != null) {
    ref.listen(appForegroundProvider, (_, _) => ref.invalidateSelf());
    // Varias partidas seguidas de la red = una sola recarga.
    final burst = Debouncer(realtimeBurstWindow);
    final sub = ref
        .read(realtimeGatewayProvider)
        .userEvents(userId)
        .where((e) => e.kind == UserEvent.games || e.kind == UserEvent.resubscribed)
        .where((e) => kind == null || e.payload['juego'] == null || e.payload['juego'] == kind.code)
        .listen((_) => burst(ref.invalidateSelf));
    ref.onDispose(() {
      burst.dispose();
      unawaited(sub.cancel());
    });
  }
  return ref.read(gamesRepositoryProvider).leaderboard(kind: kind, period: period);
}
