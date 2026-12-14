import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:icex_atlas/core/theme/icex_theme.dart';
import 'package:icex_atlas/features/games/domain/daily_games.dart';
import 'package:icex_atlas/features/games/domain/engines/sedes.dart';
import 'package:icex_atlas/features/games/presentation/game_meta.dart';
import 'package:icex_atlas/features/games/presentation/game_page.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';

class SedesBoardView extends StatefulWidget {
  const SedesBoardView({
    required this.game,
    required this.session,
    this.saved,
    this.readOnly = false,
    super.key,
  });

  final DailyGame game;
  final GameSession session;
  final Map<String, dynamic>? saved;
  final bool readOnly;

  @override
  State<SedesBoardView> createState() => _SedesBoardViewState();
}

class _SedesBoardViewState extends State<SedesBoardView> {
  late SedesBoard _board = () {
    final b = SedesBoard.fromJson(widget.game.contenido);
    return widget.saved == null ? b : b.restore(widget.saved!);
  }();
  int? _lastDragCell;

  void _apply(SedesBoard next) {
    if (widget.readOnly || identical(next, _board)) return;
    setState(() => _board = next);
    widget.session.save(next.toJson());
    if (next.isSolved) {
      unawaited(
        widget.session.finish(
          GameSubmission(
            puzzleId: widget.game.id,
            kind: GameKind.sedes,
            answer: {'queens': next.answer()},
            elapsed: widget.session.elapsed,
          ),
        ),
      );
    }
  }

  int? _cellAt(Offset p, double cell) {
    final n = _board.size;
    final c = (p.dx / cell).floor();
    final r = (p.dy / cell).floor();
    if (r < 0 || c < 0 || r >= n || c >= n) return null;
    return _board.index(r, c);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final conflicts = _board.conflicts();
    final placed = _board.sedes.length;
    final n = _board.size;
    return LayoutBuilder(
      builder: (context, box) {
        final side = math.min(box.maxWidth - 32, box.maxHeight - 140).clamp(220.0, 560.0);
        final cell = side / n;
        return Column(
          children: [
            const SizedBox(height: 16),
            Text(l.sedesPlaced(placed, n), style: t.titleSmall),
            const SizedBox(height: 4),
            AnimatedOpacity(
              opacity: conflicts.isEmpty ? 0 : 1,
              duration: const Duration(milliseconds: 200),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  l.sedesConflict,
                  textAlign: TextAlign.center,
                  style: t.bodySmall?.copyWith(color: IcexColors.primary),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: GestureDetector(
                onPanStart: (d) {
                  final i = _cellAt(d.localPosition, cell);
                  _lastDragCell = i;
                  if (i != null) _apply(_board.crossIfEmpty(i));
                },
                onPanUpdate: (d) {
                  final i = _cellAt(d.localPosition, cell);
                  if (i == null || i == _lastDragCell) return;
                  _lastDragCell = i;
                  _apply(_board.crossIfEmpty(i));
                },
                onPanEnd: (_) => _lastDragCell = null,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: IcexColors.foreground, width: 2.5),
                    boxShadow: const [
                      BoxShadow(color: Color(0x1A000000), blurRadius: 16, offset: Offset(0, 6)),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox.square(
                      dimension: side,
                      child: Stack(
                        children: [
                          for (var i = 0; i < n * n; i++)
                            Positioned(
                              left: (i % n) * cell,
                              top: (i ~/ n) * cell,
                              width: cell,
                              height: cell,
                              child: _SedesCell(
                                region: _board.regionAt(i),
                                mark: _board.markAt(i),
                                conflict: conflicts.contains(i),
                                dimmed:
                                    _board.markAt(i) != SedesMark.sede &&
                                    _board.completedRegions.contains(_board.regionAt(i)),
                                label: l.sedesCellLabel(
                                  i ~/ n + 1,
                                  i % n + 1,
                                  _board.regionAt(i) + 1,
                                ),
                                onTap: widget.readOnly
                                    ? null
                                    : () {
                                        unawaited(HapticFeedback.selectionClick());
                                        _apply(_board.cycle(i));
                                      },
                              ),
                            ),
                          IgnorePointer(
                            child: CustomPaint(
                              size: Size.square(side),
                              painter: _RegionBorders(_board, cell),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const Spacer(),
            if (!widget.readOnly)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: TextButton.icon(
                  onPressed: placed == 0 && !_board.marks.contains(SedesMark.cross)
                      ? null
                      : () => _apply(_board.cleared()),
                  icon: const Icon(Icons.refresh_rounded),
                  label: Text(l.gamesReset),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _SedesCell extends StatelessWidget {
  const _SedesCell({
    required this.region,
    required this.mark,
    required this.conflict,
    required this.dimmed,
    required this.label,
    this.onTap,
  });

  final int region;
  final SedesMark mark;
  final bool conflict;
  final bool dimmed;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final base = sedesPalette[region % sedesPalette.length];
    final state = switch (mark) {
      SedesMark.sede => l.sedesMarkSede,
      SedesMark.cross => l.sedesMarkCross,
      SedesMark.empty => l.sedesMarkEmpty,
    };
    return Semantics(
      button: true,
      label: '$label, $state',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          decoration: BoxDecoration(
            color: dimmed ? Color.lerp(base, Colors.white, 0.45) : base,
            border: Border.all(color: Colors.black.withValues(alpha: 0.08), width: 0.5),
          ),
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
              child: switch (mark) {
                SedesMark.sede => Container(
                  key: const ValueKey('s'),
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: conflict ? Colors.white : IcexColors.primary,
                    shape: BoxShape.circle,
                    border: conflict ? Border.all(color: IcexColors.primary, width: 2) : null,
                  ),
                  child: Icon(
                    Icons.apartment_rounded,
                    size: 18,
                    color: conflict ? IcexColors.primary : Colors.white,
                  ),
                ),
                SedesMark.cross => const Icon(
                  Icons.close_rounded,
                  key: ValueKey('x'),
                  size: 16,
                  color: Color(0x99000000),
                ),
                SedesMark.empty => const SizedBox.shrink(key: ValueKey('e')),
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Bordes gruesos entre regiones (se distinguen sin depender del color).
class _RegionBorders extends CustomPainter {
  _RegionBorders(this.board, this.cell);

  final SedesBoard board;
  final double cell;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = IcexColors.foreground
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    final n = board.size;
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        final i = board.index(r, c);
        if (c + 1 < n && board.regionAt(i) != board.regionAt(i + 1)) {
          canvas.drawLine(
            Offset((c + 1) * cell, r * cell),
            Offset((c + 1) * cell, (r + 1) * cell),
            p,
          );
        }
        if (r + 1 < n && board.regionAt(i) != board.regionAt(i + n)) {
          canvas.drawLine(
            Offset(c * cell, (r + 1) * cell),
            Offset((c + 1) * cell, (r + 1) * cell),
            p,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_RegionBorders old) => old.board.regions != board.regions || old.cell != cell;
}
