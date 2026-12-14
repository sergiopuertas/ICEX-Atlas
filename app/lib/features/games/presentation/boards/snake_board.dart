import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:icex_atlas/core/theme/icex_theme.dart';
import 'package:icex_atlas/features/games/domain/daily_games.dart';
import 'package:icex_atlas/features/games/domain/engines/snake.dart';
import 'package:icex_atlas/features/games/presentation/completion_sheet.dart';
import 'package:icex_atlas/features/games/presentation/game_page.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';

/// Serpiente con un Ticker (se sincroniza con los fotogramas y se detiene solo si la
/// pantalla no se ve) y un CustomPainter: un único repintado por paso, sin reconstruir
/// widgets.
class SnakeBoardView extends StatefulWidget {
  const SnakeBoardView({required this.game, required this.session, super.key});

  final DailyGame game;
  final GameSession session;

  @override
  State<SnakeBoardView> createState() => _SnakeBoardViewState();
}

enum _Phase { ready, playing, paused, over }

class _SnakeBoardViewState extends State<SnakeBoardView> with SingleTickerProviderStateMixin {
  late final SnakeGame _g = SnakeGame.fromJson(widget.game.contenido);
  late final Ticker _ticker = createTicker(_onFrame);
  final _repaint = ValueNotifier<int>(0);
  _Phase _phase = _Phase.ready;
  Duration _lastStep = Duration.zero;
  Duration _playStart = Duration.zero;
  Duration _now = Duration.zero;
  Offset? _dragStart;
  late final AppLifecycleListener _life = AppLifecycleListener(onHide: _pause);

  @override
  void dispose() {
    _ticker.dispose();
    _life.dispose();
    _repaint.dispose();
    super.dispose();
  }

  void _start() {
    if (_phase == _Phase.over || _phase == _Phase.ready) {
      _g.reset();
      widget.session.restart();
    }
    setState(() => _phase = _Phase.playing);
    if (!_ticker.isActive) {
      _lastStep = Duration.zero;
      _ticker.start();
    }
  }

  void _pause() {
    if (_phase != _Phase.playing) return;
    _ticker.stop();
    setState(() => _phase = _Phase.paused);
  }

  void _onFrame(Duration elapsed) {
    _now = elapsed;
    if (_lastStep == Duration.zero) {
      _lastStep = elapsed;
      _playStart = elapsed;
      return;
    }
    if (elapsed - _lastStep < _g.interval) return;
    _lastStep = elapsed;
    final ate = _g.tick();
    if (ate) unawaited(HapticFeedback.selectionClick());
    _repaint.value++;
    if (!_g.alive) unawaited(_over());
  }

  Future<void> _over() async {
    _ticker.stop();
    unawaited(HapticFeedback.heavyImpact());
    setState(() => _phase = _Phase.over);
    final played = _now - _playStart;
    if (_g.score == 0) return;
    final s = GameSubmission(
      puzzleId: widget.game.id,
      kind: GameKind.serpiente,
      answer: const {},
      // El servidor exige tiempo mínimo de 1 s y como mucho una pieza cada 100 ms.
      elapsed: Duration(milliseconds: math.max(1000, played.inMilliseconds)),
      points: _g.score,
    );
    await widget.session.finish(s);
    if (!mounted) return;
    final r = widget.game.myResult;
    await showCompletionSheet(
      context,
      kind: GameKind.serpiente,
      outcome: SubmitOutcome(
        completado: true,
        puntuacion: math.max(r?.puntuacion ?? 0, (5 * _g.score).clamp(0, 200)),
        nuevo: r == null,
      ),
      submission: s,
    );
  }

  void _swipe(Offset delta) {
    if (delta.distance < 12) return;
    final d = delta.dx.abs() > delta.dy.abs()
        ? (delta.dx > 0 ? SnakeDir.right : SnakeDir.left)
        : (delta.dy > 0 ? SnakeDir.down : SnakeDir.up);
    _g.turn(d);
  }

  KeyEventResult _key(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final d = switch (e.logicalKey) {
      LogicalKeyboardKey.arrowUp => SnakeDir.up,
      LogicalKeyboardKey.arrowDown => SnakeDir.down,
      LogicalKeyboardKey.arrowLeft => SnakeDir.left,
      LogicalKeyboardKey.arrowRight => SnakeDir.right,
      _ => null,
    };
    if (d == null) return KeyEventResult.ignored;
    if (_phase != _Phase.playing) _start();
    _g.turn(d);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final best = widget.game.myResult?.puntos ?? 0;
    return Focus(
      autofocus: true,
      onKeyEvent: _key,
      child: LayoutBuilder(
        builder: (context, box) {
          final cell = math.min((box.maxWidth - 24) / _g.cols, (box.maxHeight - 160) / _g.rows);
          final size = Size(cell * _g.cols, cell * _g.rows);
          return Column(
            children: [
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ValueListenableBuilder<int>(
                    valueListenable: _repaint,
                    builder: (_, _, _) => Semantics(
                      liveRegion: true,
                      child: Text(l.snakeScore(_g.score), style: t.titleMedium),
                    ),
                  ),
                  if (best > 0) ...[
                    const SizedBox(width: 16),
                    Text(l.snakeBest(best), style: t.bodySmall),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Center(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _phase == _Phase.playing ? _pause : _start,
                    onPanStart: (d) => _dragStart = d.localPosition,
                    onPanUpdate: (d) {
                      final s = _dragStart;
                      if (s == null) return;
                      if ((d.localPosition - s).distance > 18) {
                        if (_phase != _Phase.playing) _start();
                        _swipe(d.localPosition - s);
                        _dragStart = d.localPosition;
                      }
                    },
                    onPanEnd: (_) => _dragStart = null,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        RepaintBoundary(
                          child: CustomPaint(
                            size: size,
                            painter: _SnakePainter(_g, cell, _repaint),
                          ),
                        ),
                        if (_phase != _Phase.playing)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(switch (_phase) {
                                  _Phase.over => l.gamesGameOver,
                                  _Phase.paused => l.snakePaused,
                                  _ => l.snakeStart,
                                }, style: t.titleMedium?.copyWith(color: Colors.white)),
                                const SizedBox(height: 4),
                                Text(
                                  _phase == _Phase.over ? l.gamesPlayAgain : l.snakeSwipe,
                                  style: t.bodySmall?.copyWith(color: Colors.white70),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          );
        },
      ),
    );
  }
}

class _SnakePainter extends CustomPainter {
  _SnakePainter(this.g, this.cell, Listenable repaint) : super(repaint: repaint);

  final SnakeGame g;
  final double cell;

  static const _board = Color(0xFFF4EFE6);
  static const _board2 = Color(0xFFEDE6DA);
  static const _wall = Color(0xFF5E554F);
  static const _body = Color(0xFF2E6B1F);
  static const _head = Color(0xFF1F4D14);

  Rect _r(int i, [double inset = 0]) => Rect.fromLTWH(
    (i % g.cols) * cell + inset,
    (i ~/ g.cols) * cell + inset,
    cell - 2 * inset,
    cell - 2 * inset,
  );

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint();
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12)),
      bg..color = _board,
    );
    final alt = Paint()..color = _board2;
    for (var i = 0; i < g.cols * g.rows; i++) {
      if (((i % g.cols) + (i ~/ g.cols)).isEven) canvas.drawRect(_r(i), alt);
    }
    final wall = Paint()..color = _wall;
    for (final o in g.obstacles) {
      canvas.drawRRect(RRect.fromRectAndRadius(_r(o, 1), Radius.circular(cell * 0.2)), wall);
    }
    if (g.food >= 0) {
      final c = _r(g.food).center;
      canvas
        ..drawCircle(c, cell * 0.38, Paint()..color = IcexColors.primary)
        ..drawCircle(
          c.translate(-cell * 0.1, -cell * 0.12),
          cell * 0.1,
          Paint()..color = IcexColors.accent,
        );
    }
    final body = Paint()..color = _body;
    for (var k = g.body.length - 1; k >= 0; k--) {
      final i = g.body[k];
      final inset = k == 0 ? 0.5 : 1.5;
      canvas.drawRRect(
        RRect.fromRectAndRadius(_r(i, inset), Radius.circular(cell * 0.35)),
        k == 0 ? (Paint()..color = _head) : body,
      );
    }
    // Ojos según la dirección.
    if (g.body.isNotEmpty) {
      final h = _r(g.head).center;
      final eye = Paint()..color = Colors.white;
      final dx = g.dir.dx * cell * 0.15;
      final dy = g.dir.dy * cell * 0.15;
      final px = g.dir.dy.abs() * cell * 0.18;
      final py = g.dir.dx.abs() * cell * 0.18;
      canvas
        ..drawCircle(h.translate(dx - px, dy - py), cell * 0.09, eye)
        ..drawCircle(h.translate(dx + px, dy + py), cell * 0.09, eye);
    }
  }

  @override
  bool shouldRepaint(_SnakePainter old) => old.cell != cell;
}
