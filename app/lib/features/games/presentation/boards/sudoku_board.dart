import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:icex_atlas/core/theme/icex_theme.dart';
import 'package:icex_atlas/features/games/domain/daily_games.dart';
import 'package:icex_atlas/features/games/domain/engines/sudoku.dart';
import 'package:icex_atlas/features/games/presentation/game_page.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';

class SudokuBoardView extends StatefulWidget {
  const SudokuBoardView({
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
  State<SudokuBoardView> createState() => _SudokuBoardViewState();
}

class _SudokuBoardViewState extends State<SudokuBoardView> {
  late SudokuBoard _board = () {
    final b = SudokuBoard.fromJson(widget.game.contenido);
    return widget.saved == null ? b : b.restore(widget.saved!);
  }();
  int? _selected;
  bool _notes = false;

  void _apply(SudokuBoard next) {
    if (widget.readOnly || identical(next, _board)) return;
    setState(() => _board = next);
    widget.session.save(next.toJson());
    if (next.isSolved) {
      unawaited(
        widget.session.finish(
          GameSubmission(
            puzzleId: widget.game.id,
            kind: GameKind.sudoku,
            answer: {'grid': next.gridString()},
            elapsed: widget.session.elapsed,
          ),
        ),
      );
    }
  }

  void _input(int v) {
    final i = _selected;
    if (i == null || _board.isGiven(i)) return;
    unawaited(HapticFeedback.selectionClick());
    _apply(_notes && v != 0 ? _board.toggleNote(i, v) : _board.put(i, v));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final n = _board.size;
    final conflicts = _board.conflicts();
    final counts = _board.counts;
    final sel = _selected;
    final selValue = sel == null ? 0 : _board.values[sel];
    return LayoutBuilder(
      builder: (context, box) {
        final side = math.min(box.maxWidth - 24, box.maxHeight - 190).clamp(220.0, 560.0);
        final cell = side / n;
        return Column(
          children: [
            const SizedBox(height: 16),
            Center(
              child: Container(
                decoration: BoxDecoration(
                  color: IcexColors.card,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: IcexColors.foreground, width: 2.5),
                  boxShadow: const [
                    BoxShadow(color: Color(0x14000000), blurRadius: 14, offset: Offset(0, 5)),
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
                            child: _SudokuCell(
                              value: _board.values[i],
                              notes: _board.notes[i],
                              given: _board.isGiven(i),
                              size: n,
                              selected: sel == i,
                              related: sel != null && sel != i && _board.peers(sel).contains(i),
                              sameValue: selValue != 0 && _board.values[i] == selValue && sel != i,
                              conflict: conflicts.contains(i),
                              label: l.sudokuCellLabel(i ~/ n + 1, i % n + 1),
                              onTap: widget.readOnly ? null : () => setState(() => _selected = i),
                            ),
                          ),
                        IgnorePointer(
                          child: CustomPaint(
                            size: Size.square(side),
                            painter: _BoxLines(n, _board.boxRows, _board.boxCols, cell),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const Spacer(),
            if (!widget.readOnly) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FilterChip(
                      selected: _notes,
                      onSelected: (v) => setState(() => _notes = v),
                      avatar: Icon(
                        Icons.edit_outlined,
                        size: 16,
                        color: _notes ? Colors.white : null,
                      ),
                      label: Text(l.sudokuNotes),
                    ),
                    const SizedBox(width: 12),
                    ActionChip(
                      onPressed: () => _input(0),
                      avatar: const Icon(Icons.backspace_outlined, size: 16),
                      label: Text(l.sudokuErase),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                child: Row(
                  children: [
                    for (var v = 1; v <= n; v++)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: _NumberKey(
                            value: v,
                            done: (counts[v] ?? 0) >= n,
                            onTap: () => _input(v),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _SudokuCell extends StatelessWidget {
  const _SudokuCell({
    required this.value,
    required this.notes,
    required this.given,
    required this.size,
    required this.selected,
    required this.related,
    required this.sameValue,
    required this.conflict,
    required this.label,
    this.onTap,
  });

  final int value;
  final Set<int> notes;
  final bool given;
  final int size;
  final bool selected;
  final bool related;
  final bool sameValue;
  final bool conflict;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bg = selected
        ? IcexColors.accent.withValues(alpha: 0.55)
        : sameValue
        ? IcexColors.accent.withValues(alpha: 0.28)
        : related
        ? IcexColors.muted
        : IcexColors.card;
    final color = conflict
        ? IcexColors.primary
        : given
        ? IcexColors.foreground
        : const Color(0xFF1F4E8C);
    return Semantics(
      button: onTap != null,
      selected: selected,
      label: '$label, ${value == 0 ? '—' : value}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          decoration: BoxDecoration(
            color: bg,
            border: Border.all(color: IcexColors.border, width: 0.5),
          ),
          alignment: Alignment.center,
          child: value != 0
              ? Text(
                  '$value',
                  style: TextStyle(
                    fontFamily: IcexTheme.display,
                    fontSize: size == 9 ? 22 : 26,
                    fontWeight: given ? FontWeight.w700 : FontWeight.w500,
                    color: color,
                  ),
                )
              : notes.isEmpty
              ? null
              : Padding(
                  padding: const EdgeInsets.all(2),
                  child: GridView.count(
                    crossAxisCount: size == 9 ? 3 : 3,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: EdgeInsets.zero,
                    children: [
                      for (var v = 1; v <= size; v++)
                        Center(
                          child: Text(
                            notes.contains(v) ? '$v' : '',
                            style: const TextStyle(fontSize: 9, color: IcexColors.mutedForeground),
                          ),
                        ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

class _NumberKey extends StatelessWidget {
  const _NumberKey({required this.value, required this.done, required this.onTap});

  final int value;
  final bool done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: done ? IcexColors.muted : IcexColors.card,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: const BorderSide(color: IcexColors.border),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: SizedBox(
        height: 52,
        child: Center(
          child: Text(
            '$value',
            style: TextStyle(
              fontFamily: IcexTheme.display,
              fontSize: 22,
              fontWeight: FontWeight.w600,
              color: done ? IcexColors.mutedForeground : IcexColors.foreground,
            ),
          ),
        ),
      ),
    ),
  );
}

class _BoxLines extends CustomPainter {
  _BoxLines(this.n, this.boxRows, this.boxCols, this.cell);

  final int n;
  final int boxRows;
  final int boxCols;
  final double cell;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = IcexColors.foreground
      ..strokeWidth = 2;
    for (var c = boxCols; c < n; c += boxCols) {
      canvas.drawLine(Offset(c * cell, 0), Offset(c * cell, size.height), p);
    }
    for (var r = boxRows; r < n; r += boxRows) {
      canvas.drawLine(Offset(0, r * cell), Offset(size.width, r * cell), p);
    }
  }

  @override
  bool shouldRepaint(_BoxLines old) => old.cell != cell || old.n != n;
}
