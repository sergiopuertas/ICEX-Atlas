import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:icex_atlas/core/theme/icex_theme.dart';
import 'package:icex_atlas/features/games/domain/daily_games.dart';
import 'package:icex_atlas/features/games/domain/engines/crossword.dart';
import 'package:icex_atlas/features/games/presentation/game_page.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';

const _solvedColor = Color(0xFFD6EFD9);
const _solvedText = Color(0xFF1E5E2E);

class CrosswordBoardView extends StatefulWidget {
  const CrosswordBoardView({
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
  State<CrosswordBoardView> createState() => _CrosswordBoardViewState();
}

class _CrosswordBoardViewState extends State<CrosswordBoardView> {
  late Crossword _cw = () {
    final c = Crossword.fromJson(widget.game.id, widget.game.contenido);
    final answers = (widget.game.solucion?['answers'] as List?)?.cast<String>();
    if (widget.readOnly && answers != null && widget.saved == null) {
      // Ya resuelto en otro dispositivo: se pinta la solución.
      var out = c;
      for (final w in c.words) {
        final cells = w.cells;
        for (var k = 0; k < cells.length && k < answers[w.index].length; k++) {
          out = out.withLetter(cells[k].$1, cells[k].$2, answers[w.index][k]);
        }
      }
      return out;
    }
    return widget.saved == null ? c : c.restore(widget.saved!);
  }();
  late CrosswordWord _word = _cw.words.firstWhere(
    (w) => !_cw.isWordSolved(w),
    orElse: () => _cw.words.first,
  );
  late (int, int) _cell = _firstFree(_word);

  (int, int) _firstFree(CrosswordWord w) {
    final locked = _cw.lockedCells;
    return w.cells.firstWhere(
      (rc) => _cw.letterAt(rc.$1, rc.$2).isEmpty && !locked.contains(rc),
      orElse: () => w.cells.first,
    );
  }

  void _tapCell(int r, int c) {
    if (!_cw.isCell(r, c)) return;
    final ids = _cw.wordsAt(r, c);
    setState(() {
      if (_cell == (r, c) && ids.length > 1) {
        // Segundo toque en la misma casilla: cambia de dirección.
        _word = _cw.words[ids.firstWhere((i) => i != _word.index, orElse: () => ids.first)];
      } else if (!ids.contains(_word.index)) {
        _word = _cw.words[ids.first];
      }
      _cell = (r, c);
    });
  }

  void _selectWord(CrosswordWord w) => setState(() {
    _word = w;
    _cell = _firstFree(w);
  });

  void _type(String letter) {
    if (widget.readOnly) return;
    final locked = _cw.lockedCells;
    if (locked.contains(_cell)) {
      final next = _cw.nextCell(_word, _cell);
      if (next == null) return;
      _cell = next;
    }
    unawaited(HapticFeedback.selectionClick());
    final before = _cw.isWordSolved(_word);
    final updated = _cw.withLetter(_cell.$1, _cell.$2, letter);
    setState(() {
      _cw = updated;
      if (!before && updated.isWordSolved(_word)) {
        unawaited(HapticFeedback.lightImpact());
        final nxt = updated.nextUnsolved(_word);
        if (nxt != null) {
          _word = nxt;
          _cell = _firstFree(nxt);
        }
      } else {
        _cell = updated.nextCell(_word, _cell) ?? _cell;
      }
    });
    _afterChange();
  }

  void _backspace() {
    if (widget.readOnly) return;
    final locked = _cw.lockedCells;
    var target = _cell;
    if (_cw.letterAt(target.$1, target.$2).isEmpty || locked.contains(target)) {
      final prev = _cw.previousCell(_word, target);
      if (prev == null) return;
      target = prev;
    }
    if (locked.contains(target)) {
      setState(() => _cell = target);
      return;
    }
    setState(() {
      _cw = _cw.withLetter(target.$1, target.$2, '');
      _cell = target;
    });
    _afterChange();
  }

  void _afterChange() {
    widget.session.save(_cw.toJson());
    if (_cw.isSolved) {
      unawaited(
        widget.session.finish(
          GameSubmission(
            puzzleId: widget.game.id,
            kind: GameKind.crucigrama,
            answer: {'answers': _cw.answers()},
            elapsed: widget.session.elapsed,
          ),
        ),
      );
    }
  }

  void _step(int delta) {
    final ws = _cw.words;
    _selectWord(ws[(_word.index + delta) % ws.length]);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    final locked = _cw.lockedCells;
    final active = _word.cells.toSet();
    final solved = _cw.words.where(_cw.isWordSolved).length;
    return LayoutBuilder(
      builder: (context, box) {
        final keyboardH = widget.readOnly ? 0.0 : 168.0;
        final maxW = box.maxWidth - 24;
        final maxH = box.maxHeight - keyboardH - 120;
        final cell = math.min(maxW / _cw.cols, maxH / _cw.rows).clamp(26.0, 54.0);
        return Column(
          children: [
            const SizedBox(height: 10),
            Text(l.crosswordWords(solved, _cw.words.length), style: t.bodySmall),
            const SizedBox(height: 8),
            Expanded(
              child: Center(
                child: SizedBox(
                  width: cell * _cw.cols,
                  height: cell * _cw.rows,
                  child: Stack(
                    children: [
                      for (var r = 0; r < _cw.rows; r++)
                        for (var c = 0; c < _cw.cols; c++)
                          if (_cw.isCell(r + _cw.top, c + _cw.left))
                            Positioned(
                              left: c * cell,
                              top: r * cell,
                              width: cell,
                              height: cell,
                              child: _CrossCell(
                                letter: _cw.letterAt(r + _cw.top, c + _cw.left),
                                number: _cw.numberAt(r + _cw.top, c + _cw.left),
                                selected: _cell == (r + _cw.top, c + _cw.left),
                                inWord: active.contains((r + _cw.top, c + _cw.left)),
                                solved: locked.contains((r + _cw.top, c + _cw.left)),
                                onTap: () => _tapCell(r + _cw.top, c + _cw.left),
                              ),
                            ),
                    ],
                  ),
                ),
              ),
            ),
            _ClueBar(
              word: _word,
              solved: _cw.isWordSolved(_word),
              onPrev: () => _step(-1),
              onNext: () => _step(1),
              onList: () => _showClues(context),
            ),
            if (!widget.readOnly) _LetterKeyboard(onLetter: _type, onBackspace: _backspace),
          ],
        );
      },
    );
  }

  Future<void> _showClues(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final picked = await showModalBottomSheet<CrosswordWord>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        builder: (context, scroll) => ListView(
          controller: scroll,
          children: [
            for (final dir in WordDir.values) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Text(
                  dir == WordDir.across ? l.crosswordAcross : l.crosswordDown,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              for (final w in _cw.words.where((w) => w.dir == dir))
                ListTile(
                  dense: true,
                  leading: Text('${w.number}', style: Theme.of(context).textTheme.titleMedium),
                  title: Text(w.clue),
                  trailing: _cw.isWordSolved(w)
                      ? const Icon(Icons.check_rounded, color: _solvedText)
                      : Text('${w.length}', style: Theme.of(context).textTheme.bodySmall),
                  onTap: () => Navigator.pop(context, w),
                ),
            ],
          ],
        ),
      ),
    );
    if (picked != null) _selectWord(picked);
  }
}

class _CrossCell extends StatelessWidget {
  const _CrossCell({
    required this.letter,
    required this.number,
    required this.selected,
    required this.inWord,
    required this.solved,
    required this.onTap,
  });

  final String letter;
  final int? number;
  final bool selected;
  final bool inWord;
  final bool solved;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = selected
        ? IcexColors.accent
        : solved
        ? _solvedColor
        : inWord
        ? IcexColors.accent.withValues(alpha: 0.3)
        : IcexColors.card;
    return Semantics(
      button: true,
      selected: selected,
      label: letter.isEmpty ? '${number ?? ''} —' : '${number ?? ''} $letter',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          margin: const EdgeInsets.all(1),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: IcexColors.foreground.withValues(alpha: 0.7)),
          ),
          child: Stack(
            children: [
              if (number != null)
                Positioned(
                  left: 3,
                  top: 1,
                  child: Text(
                    '$number',
                    style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: IcexColors.foreground,
                    ),
                  ),
                ),
              Center(
                child: Text(
                  letter,
                  style: TextStyle(
                    fontFamily: IcexTheme.display,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: solved ? _solvedText : IcexColors.foreground,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ClueBar extends StatelessWidget {
  const _ClueBar({
    required this.word,
    required this.solved,
    required this.onPrev,
    required this.onNext,
    required this.onList,
  });

  final CrosswordWord word;
  final bool solved;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onList;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: solved ? _solvedColor : IcexColors.accent.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          IconButton(onPressed: onPrev, icon: const Icon(Icons.chevron_left_rounded), tooltip: '‹'),
          Expanded(
            child: InkWell(
              onTap: onList,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Semantics(
                  liveRegion: true,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text:
                              '${word.number} ${word.dir == WordDir.across ? l.crosswordAcross : l.crosswordDown} · ',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextSpan(text: word.clue),
                      ],
                    ),
                    style: t.bodyMedium,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            onPressed: onNext,
            icon: const Icon(Icons.chevron_right_rounded),
            tooltip: '›',
          ),
        ],
      ),
    );
  }
}

/// Teclado propio (QWERTY con Ñ): sin el teclado del sistema, que taparía el tablero.
class _LetterKeyboard extends StatelessWidget {
  const _LetterKeyboard({required this.onLetter, required this.onBackspace});

  final ValueChanged<String> onLetter;
  final VoidCallback onBackspace;

  static const _rows = ['QWERTYUIOP', 'ASDFGHJKLÑ', 'ZXCVBNM'];

  @override
  Widget build(BuildContext context) => Container(
    color: IcexColors.muted,
    padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final row in _rows)
          Row(
            children: [
              if (row.length < 10) const Spacer(),
              for (final ch in row.split(''))
                Expanded(
                  flex: 2,
                  child: _Key(label: ch, onTap: () => onLetter(ch)),
                ),
              if (row.length < 10) ...[
                Expanded(
                  flex: 4,
                  child: _Key(icon: Icons.backspace_outlined, label: '⌫', onTap: onBackspace),
                ),
                const Spacer(),
              ],
            ],
          ),
      ],
    ),
  );
}

class _Key extends StatelessWidget {
  const _Key({required this.label, required this.onTap, this.icon});

  final String label;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(2.5),
    child: Material(
      color: IcexColors.card,
      borderRadius: BorderRadius.circular(6),
      elevation: 0.5,
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Center(
            child: icon != null
                ? Icon(icon, size: 20, semanticLabel: label)
                : Text(label, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
          ),
        ),
      ),
    ),
  );
}
