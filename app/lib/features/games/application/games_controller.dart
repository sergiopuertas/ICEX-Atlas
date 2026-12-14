import 'dart:async';

import 'package:icex_atlas/core/auth/session_controller.dart';
import 'package:icex_atlas/core/errors/failure.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/core/utils/debouncer.dart';
import 'package:icex_atlas/features/games/domain/daily_games.dart';
import 'package:icex_atlas/features/messaging/data/realtime_gateway.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'games_controller.g.dart';

/// Pasatiempos de hoy. Vive toda la sesión (la tarjeta de Inicio y la sección comparten
/// una sola carga) y funciona sin conexión: muestra lo último guardado y deja pendientes
/// los resultados, que se envían en cuanto vuelve la red.
@Riverpod(keepAlive: true)
class GamesController extends _$GamesController {
  @override
  Future<DailyGames> build() async {
    if (ref.watch(sessionUserIdProvider) == null) {
      return const DailyGames(fecha: '', games: []);
    }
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
      final fresh = await ref.read(gamesRepositoryProvider).today();
      if (ref.mounted) state = AsyncData(fresh);
    } on Object {
      // conservar lo que hay
    }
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
    // Varias partidas seguidas de la red = una sola recarga.
    final burst = Debouncer(realtimeBurstWindow);
    final sub = ref
        .read(realtimeGatewayProvider)
        .userEvents(userId)
        .where((e) => e.kind == UserEvent.games)
        .where((e) => kind == null || e.payload['juego'] == null || e.payload['juego'] == kind.code)
        .listen((_) => burst(ref.invalidateSelf));
    ref.onDispose(() {
      burst.dispose();
      unawaited(sub.cancel());
    });
  }
  return ref.read(gamesRepositoryProvider).leaderboard(kind: kind, period: period);
}
