import 'dart:convert';

import 'package:drift/drift.dart' show StringExpressionOperators, Value;
import 'package:icex_atlas/core/api/api_client.dart';
import 'package:icex_atlas/core/db/app_database.dart';
import 'package:icex_atlas/features/games/domain/daily_games.dart';

/// Acceso a los pasatiempos: API (`games_*`) y almacenamiento local (Drift, tabla de
/// páginas en caché) para jugar sin conexión.
///
/// Claves locales (se borran al cerrar sesión con el resto de datos del socio):
/// - `games:today`              última respuesta de `games_today`
/// - `games:progress:<id>`      partida a medias (se retoma donde se dejó)
/// - `games:pending:<id>`       resultado terminado sin conexión, por enviar
class GamesRepository {
  const GamesRepository(this._api, this._db);

  final ApiClient _api;
  final AppDatabase _db;

  static const _todayKey = 'games:today';
  static String _progressKey(String id) => 'games:progress:$id';
  static String _pendingKey(String id) => 'games:pending:$id';

  // ------------------------------------------------------------------ API ---

  Future<DailyGames> today() async {
    final j = await _api.rpcJson('games_today');
    await _put(_todayKey, j);
    return DailyGames.fromJson(j);
  }

  Future<SubmitOutcome> submit(GameSubmission s) async => SubmitOutcome.fromJson(
    await _api.rpcJson('games_submit', {
      'p_puzzle': s.puzzleId,
      'p_respuesta': {...s.answer, if (s.points != null) 'puntos': s.points},
      'p_tiempo_ms': s.elapsed.inMilliseconds,
      'p_movimientos': s.moves,
    }),
  );

  Future<List<LeaderboardEntry>> leaderboard({
    required LeaderboardPeriod period,
    GameKind? kind,
  }) async {
    final j = await _api.rpcJson('games_leaderboard', {
      'p_juego': kind?.code,
      'p_periodo': period.name,
    });
    return [
      for (final i in j['items'] as List? ?? const [])
        LeaderboardEntry.fromJson(Map<String, dynamic>.from(i as Map)),
    ];
  }

  /// Devuelve cuántos retos se han enviado (se omite a quien ya ha jugado o no es de tu red).
  Future<int> challenge(String puzzleId, List<String> userIds) async =>
      ((await _api.rpc('games_challenge', {'p_puzzle': puzzleId, 'p_to': userIds})) as num?)
          ?.toInt() ??
      0;

  Future<GameSettings> updateSettings(GameSettings s) async => GameSettings.fromJson(
    await _api.rpcJson('games_update_settings', {'p_settings': s.toJson()}),
  );

  // ---------------------------------------------------------------- local ---

  Future<DailyGames?> cachedToday() async {
    final j = await _get(_todayKey);
    return j == null ? null : DailyGames.fromJson(j, offline: true);
  }

  Future<void> cacheToday(DailyGames d) => _put(_todayKey, d.toJson());

  Future<Map<String, dynamic>?> progress(String puzzleId) => _get(_progressKey(puzzleId));

  Future<void> saveProgress(String puzzleId, Map<String, dynamic> state) =>
      _put(_progressKey(puzzleId), state);

  Future<void> clearProgress(String puzzleId) => _delete(_progressKey(puzzleId));

  /// Si el usuario ya vio las instrucciones de este juego en este dispositivo.
  Future<bool> helpSeen(GameKind kind) async => await _get('games:help-seen:${kind.name}') != null;

  Future<void> markHelpSeen(GameKind kind) => _put('games:help-seen:${kind.name}', const {'v': 1});

  Future<void> savePending(GameSubmission s) => _put(_pendingKey(s.puzzleId), s.toJson());

  Future<void> clearPending(String puzzleId) => _delete(_pendingKey(puzzleId));

  Future<List<GameSubmission>> pending() async {
    final rows = await (_db.select(
      _db.cachedPages,
    )..where((t) => t.key.like('games:pending:%'))).get();
    return [
      for (final r in rows)
        GameSubmission.fromJson(Map<String, dynamic>.from(jsonDecode(r.json) as Map)),
    ];
  }

  Future<Map<String, dynamic>?> _get(String key) async {
    final row = await (_db.select(
      _db.cachedPages,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    if (row == null) return null;
    try {
      return Map<String, dynamic>.from(jsonDecode(row.json) as Map);
    } on FormatException {
      return null;
    }
  }

  Future<void> _put(String key, Map<String, dynamic> json) => _db
      .into(_db.cachedPages)
      .insertOnConflictUpdate(
        CachedPagesCompanion(
          key: Value(key),
          json: Value(jsonEncode(json)),
          updatedAt: Value(DateTime.now()),
        ),
      );

  Future<void> _delete(String key) =>
      (_db.delete(_db.cachedPages)..where((t) => t.key.equals(key))).go();
}
