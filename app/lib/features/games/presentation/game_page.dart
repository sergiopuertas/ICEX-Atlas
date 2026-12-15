import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icex_atlas/core/errors/failure.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/core/sound/ui_sounds.dart';
import 'package:icex_atlas/core/theme/icex_theme.dart';
import 'package:icex_atlas/features/games/application/games_controller.dart';
import 'package:icex_atlas/features/games/data/games_repository.dart';
import 'package:icex_atlas/features/games/domain/daily_games.dart';
import 'package:icex_atlas/features/games/domain/engines/common.dart';
import 'package:icex_atlas/features/games/presentation/boards/crossword_board.dart';
import 'package:icex_atlas/features/games/presentation/boards/memory_board.dart';
import 'package:icex_atlas/features/games/presentation/boards/mercado_board.dart';
import 'package:icex_atlas/features/games/presentation/boards/sedes_board.dart';
import 'package:icex_atlas/features/games/presentation/boards/snake_board.dart';
import 'package:icex_atlas/features/games/presentation/boards/sudoku_board.dart';
import 'package:icex_atlas/features/games/presentation/completion_sheet.dart';
import 'package:icex_atlas/features/games/presentation/game_meta.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';
import 'package:icex_atlas/shared/widgets/common.dart';

/// Partida en curso: reloj (se pausa al salir de la app), guardado de la partida a medias
/// y envío del resultado. Cada tablero solo conoce esta interfaz.
class GameSession {
  GameSession._(this._onSave, this._onFinish, Duration start) : _base = start;

  final void Function(Map<String, dynamic>) _onSave;

  /// Envía el resultado; `false` si el servidor no lo aceptó (se puede volver a intentar).
  final Future<bool> Function(GameSubmission) _onFinish;
  final Duration _base;
  final _watch = Stopwatch();
  final elapsedTick = ValueNotifier<Duration>(Duration.zero);
  bool finished = false;

  Duration get elapsed => _base + _watch.elapsed;

  void start() {
    if (!finished) _watch.start();
  }

  void pause() => _watch.stop();

  /// Guarda el estado del tablero (con el tiempo jugado) para retomarlo.
  void save(Map<String, dynamic> board) {
    if (!finished) _onSave({'board': board, 'elapsed_ms': elapsed.inMilliseconds});
  }

  Future<void> finish(GameSubmission s) async {
    if (finished && !s.kind.replayable) return;
    finished = !s.kind.replayable;
    _watch.stop();
    final accepted = await _onFinish(s);
    // Si no se aceptó, la partida sigue abierta: antes quedaba «terminada» y el tablero ya
    // no volvía a enviar, así que parecía imposible de resolver.
    if (!accepted && !s.kind.replayable) {
      finished = false;
      start();
    }
  }

  /// Serpiente se reinicia a cada partida (no lleva reloj acumulado).
  void restart() {
    _watch
      ..reset()
      ..start();
  }
}

class GamePage extends ConsumerStatefulWidget {
  const GamePage({required this.kind, super.key});

  final GameKind kind;

  @override
  ConsumerState<GamePage> createState() => _GamePageState();
}

class _GamePageState extends ConsumerState<GamePage> {
  GameSession? _session;
  Map<String, dynamic>? _saved;
  String? _loadedFor;
  Timer? _tick;
  Timer? _saveDebounce;
  Map<String, dynamic>? _pendingSave;
  late final AppLifecycleListener _lifecycle;
  int _resetCount = 0;

  /// Guardado aparte: en dispose() ya no se puede usar `ref`.
  late final GamesRepository _repo;

  @override
  void initState() {
    super.initState();
    _repo = ref.read(gamesRepositoryProvider);
    _lifecycle = AppLifecycleListener(
      onHide: () {
        _session?.pause();
        _flushSave();
      },
      onShow: () => _session?.start(),
    );
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      final s = _session;
      if (s != null) s.elapsedTick.value = s.elapsed;
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _tick?.cancel();
    _flushSave();
    _session?.pause();
    super.dispose();
  }

  /// Último tablero guardado (o el recuperado al entrar), para guardar el reloj aunque no
  /// se haya movido ficha.
  Map<String, dynamic>? _lastBoard;

  void _flushSave() {
    _saveDebounce?.cancel();
    final id = _loadedFor;
    final session = _session;
    if (id == null) return;
    var p = _pendingSave;
    // Antes solo se guardaba el tiempo al mover ficha: quien entraba, miraba el tablero y
    // salía volvía a empezar de cero (y podía pensar la solución sin reloj). Ahora el tiempo
    // jugado se guarda siempre al salir.
    if (p == null && session != null && !session.finished && !widget.kind.replayable) {
      p = {'board': ?_lastBoard, 'elapsed_ms': session.elapsed.inMilliseconds};
    }
    if (p != null) {
      if (p['board'] is Map) _lastBoard = Map<String, dynamic>.from(p['board'] as Map);
      unawaited(_repo.saveProgress(id, p));
      _pendingSave = null;
    }
  }

  Future<void> _prepare(DailyGame game) async {
    if (_loadedFor == game.id) return;
    _loadedFor = game.id;
    final saved = await ref.read(gamesRepositoryProvider).progress(game.id);
    if (!mounted) return;
    final start = Duration(milliseconds: (saved?['elapsed_ms'] as num?)?.toInt() ?? 0);
    setState(() {
      _saved = saved?['board'] is Map ? Map<String, dynamic>.from(saved!['board'] as Map) : null;
      _lastBoard = _saved;
      _session = GameSession._(
        (state) {
          _pendingSave = state;
          _saveDebounce?.cancel();
          _saveDebounce = Timer(const Duration(milliseconds: 600), _flushSave);
        },
        (s) => _finish(game, s),
        game.kind == GameKind.serpiente ? Duration.zero : start,
      )..start();
    });
    if (!game.played) await _maybeShowHelp();
  }

  /// La primera vez que se abre cada juego se explican las reglas, con el reloj parado.
  Future<void> _maybeShowHelp() async {
    final repo = _repo;
    if (await repo.helpSeen(widget.kind) || !mounted) return;
    await repo.markHelpSeen(widget.kind);
    if (mounted) await _showHelp();
  }

  Future<void> _showHelp() async {
    final s = _session;
    s?.pause();
    await showGameHelp(context, widget.kind);
    if (mounted) s?.start();
  }

  Future<bool> _finish(DailyGame game, GameSubmission s) async {
    unawaited(HapticFeedback.mediumImpact());
    final l = AppLocalizations.of(context);
    final games = ref.read(gamesControllerProvider.notifier);
    try {
      final out = await games.submit(s);
      if (!mounted) return true;
      ref.read(uiSoundsProvider).play(out.completado ? UiSound.win : UiSound.finish);
      if (game.kind == GameKind.serpiente) return true; // la serpiente muestra su propio final
      await showCompletionSheet(context, kind: game.kind, outcome: out, submission: s);
      return true;
    } on AppFailure catch (e) {
      // Un pasatiempo de otro día (la app llevaba abierta desde entonces) o que ya no existe:
      // se cargan los de hoy y se explica, en vez de dejar el tablero sin salida.
      final stale = e is NotFoundFailure || e.message.contains('ya no admite');
      if (stale) unawaited(games.refresh());
      if (mounted) showSnack(context, stale ? l.gamesStale : ErrorView.messageFor(l, e));
      return false;
    } on Object catch (e) {
      if (mounted) showSnack(context, ErrorView.messageFor(l, e));
      return false;
    }
  }

  Future<void> _reset(DailyGame game) async {
    await ref.read(gamesRepositoryProvider).clearProgress(game.id);
    if (!mounted) return;
    setState(() {
      _saved = null;
      _lastBoard = null;
      _resetCount++;
      _session = GameSession._(_session!._onSave, _session!._onFinish, _session!.elapsed)..start();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final games = ref.watch(gamesControllerProvider);
    final game = games.value?.byKind(widget.kind);
    if (game != null) unawaited(_prepare(game));
    final session = _session;
    final done = game?.played ?? false;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.kind.title(l)),
        actions: [
          if (session != null && widget.kind.timed && !done)
            Center(
              child: ValueListenableBuilder<Duration>(
                valueListenable: session.elapsedTick,
                builder: (_, d, _) => Semantics(
                  label: '${l.gamesTime}: ${formatDuration(d)}',
                  excludeSemantics: true,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.timer_outlined, size: 16, color: Colors.white),
                        const SizedBox(width: 4),
                        Text(
                          formatDuration(d),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          IconButton(
            tooltip: l.gamesHelp,
            icon: const Icon(Icons.help_outline),
            onPressed: () => unawaited(_showHelp()),
          ),
          if (!done && widget.kind != GameKind.serpiente && game != null)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert),
              onSelected: (v) {
                if (v == 'reset') unawaited(_reset(game));
              },
              itemBuilder: (_) => [PopupMenuItem(value: 'reset', child: Text(l.gamesReset))],
            ),
        ],
      ),
      body: switch (games) {
        AsyncValue(:final error?) when game == null => ErrorView(
          error: error,
          onRetry: () => ref.invalidate(gamesControllerProvider),
        ),
        _ when game == null || session == null => const LoadingView(),
        _ => SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (done && !widget.kind.replayable)
                _DoneBanner(game: game)
              else if (game.challenges.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Text(
                    l.gamesChallengedBy(game.challenges.first.from.nombre, widget.kind.title(l)),
                    style: t.bodyMedium?.copyWith(
                      color: IcexColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              Expanded(
                child: KeyedSubtree(
                  key: ValueKey('${game.id}-$_resetCount'),
                  child: _board(game, session),
                ),
              ),
            ],
          ),
        ),
      },
    );
  }

  Widget _board(DailyGame game, GameSession session) {
    final readOnly = game.played && !game.kind.replayable;
    return switch (game.kind) {
      GameKind.sedes => SedesBoardView(
        game: game,
        session: session,
        saved: _saved,
        readOnly: readOnly,
      ),
      GameKind.sudoku => SudokuBoardView(
        game: game,
        session: session,
        saved: _saved,
        readOnly: readOnly,
      ),
      GameKind.crucigrama => CrosswordBoardView(
        game: game,
        session: session,
        saved: _saved,
        readOnly: readOnly,
      ),
      GameKind.mercado => MercadoBoardView(
        game: game,
        session: session,
        saved: _saved,
        readOnly: readOnly,
      ),
      GameKind.memoria => MemoryBoardView(game: game, session: session, saved: _saved),
      GameKind.serpiente => SnakeBoardView(game: game, session: session),
    };
  }
}

/// Ya jugado hoy: resultado y acceso a compartir / retar.
class _DoneBanner extends StatelessWidget {
  const _DoneBanner({required this.game});

  final DailyGame game;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final r = game.myResult!;
    return Material(
      color: IcexColors.card,
      shape: const Border(bottom: BorderSide(color: IcexColors.border)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        child: Row(
          children: [
            Icon(
              r.completado ? Icons.check_circle_rounded : Icons.flag_rounded,
              color: r.completado ? const Color(0xFF1E7B3C) : IcexColors.mutedForeground,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                [
                  if (game.kind.timed) formatDuration(r.tiempo),
                  l.gamesPoints(r.puntuacion),
                  if (r.pending) l.gamesPendingSend,
                ].join(' · '),
                style: t.titleSmall,
              ),
            ),
            TextButton.icon(
              onPressed: () => showCompletionSheet(
                context,
                kind: game.kind,
                outcome: SubmitOutcome(
                  completado: r.completado,
                  puntuacion: r.puntuacion,
                  nuevo: false,
                ),
                submission: GameSubmission(
                  puzzleId: game.id,
                  kind: game.kind,
                  answer: const {},
                  elapsed: r.tiempo,
                  moves: r.movimientos,
                  hints: r.pistas,
                  points: r.puntos,
                  completed: r.completado,
                ),
              ),
              icon: const Icon(Icons.ios_share_rounded, size: 18),
              label: Text(l.gamesShareOut),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showGameHelp(BuildContext context, GameKind kind) {
  final l = AppLocalizations.of(context);
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                GameIcon(kind: kind, size: 40),
                const SizedBox(width: 12),
                Expanded(child: Text(kind.title(l), style: Theme.of(context).textTheme.titleLarge)),
              ],
            ),
            const SizedBox(height: 16),
            Text(kind.help(l), style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.pop(context),
                child: Text(l.gamesHelpOk),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Icono cuadrado redondeado del pasatiempo.
class GameIcon extends StatelessWidget {
  const GameIcon({required this.kind, this.size = 44, this.done = false, super.key});

  final GameKind kind;
  final double size;
  final bool done;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: kind.color,
            borderRadius: BorderRadius.circular(size * 0.28),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [kind.color, Color.lerp(kind.color, Colors.black, 0.25)!],
            ),
          ),
          child: Icon(kind.icon, color: Colors.white, size: size * 0.55),
        ),
        if (done)
          Positioned(
            right: -3,
            bottom: -3,
            child: Container(
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
              child: Icon(
                Icons.check_circle_rounded,
                size: size * 0.42,
                color: const Color(0xFF1E7B3C),
              ),
            ),
          ),
      ],
    ),
  );
}
