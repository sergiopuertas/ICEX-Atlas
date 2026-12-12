import 'dart:math' as math;

import 'package:icex_atlas/features/games/domain/engines/common.dart';

enum WordDir { across, down }

class CrosswordWord {
  const CrosswordWord({
    required this.index,
    required this.number,
    required this.dir,
    required this.row,
    required this.col,
    required this.length,
    required this.clue,
    required this.hash,
  });

  final int index;
  final int number;
  final WordDir dir;
  final int row;
  final int col;
  final int length;
  final String clue;

  /// `sha256('<puzzle_id>:<índice>:<RESPUESTA>')`: se comprueba sin conocer la respuesta.
  final String hash;

  /// Casillas (fila, columna) de la palabra, de la primera a la última.
  List<(int, int)> get cells => [
    for (var k = 0; k < length; k++)
      if (dir == WordDir.across) (row, col + k) else (row + k, col),
  ];
}

/// Crucigrama libre: las palabras se cruzan y no todas las casillas se usan. Cada palabra
/// se marca como correcta en cuanto está completa y su resumen coincide con el del servidor.
class Crossword {
  Crossword({required this.puzzleId, required this.words, Map<(int, int), String>? letters})
    : letters = Map.unmodifiable(letters ?? const {}) {
    var minR = 1 << 30;
    var minC = 1 << 30;
    var maxR = 0;
    var maxC = 0;
    for (final w in words) {
      for (final (r, c) in w.cells) {
        minR = math.min(minR, r);
        minC = math.min(minC, c);
        maxR = math.max(maxR, r);
        maxC = math.max(maxC, c);
        (_wordsAt[(r, c)] ??= []).add(w.index);
      }
      _numbers[(w.row, w.col)] = w.number;
    }
    top = minR;
    left = minC;
    rows = maxR - minR + 1;
    cols = maxC - minC + 1;
  }

  factory Crossword.fromJson(String puzzleId, Map<String, dynamic> c) {
    final hashes = (c['hashes'] as List? ?? const []).cast<String>();
    final raw = (c['words'] as List).cast<Map<String, dynamic>>();
    return Crossword(
      puzzleId: puzzleId,
      words: [
        for (var i = 0; i < raw.length; i++)
          CrosswordWord(
            index: i,
            number: (raw[i]['n'] as num).toInt(),
            dir: raw[i]['dir'] == 'V' ? WordDir.down : WordDir.across,
            row: (raw[i]['row'] as num).toInt(),
            col: (raw[i]['col'] as num).toInt(),
            length: (raw[i]['len'] as num).toInt(),
            clue: raw[i]['clue'] as String,
            hash: i < hashes.length ? hashes[i] : '',
          ),
      ],
    );
  }

  final String puzzleId;
  final List<CrosswordWord> words;
  final Map<(int, int), String> letters;

  final Map<(int, int), List<int>> _wordsAt = {};
  final Map<(int, int), int> _numbers = {};

  /// Recorte del tablero (fila y columna de origen y tamaño) para no pintar huecos vacíos.
  late final int top;
  late final int left;
  late final int rows;
  late final int cols;

  bool isCell(int r, int c) => _wordsAt.containsKey((r, c));

  int? numberAt(int r, int c) => _numbers[(r, c)];

  List<int> wordsAt(int r, int c) => _wordsAt[(r, c)] ?? const [];

  String letterAt(int r, int c) => letters[(r, c)] ?? '';

  Crossword withLetter(int r, int c, String letter) {
    if (!isCell(r, c)) return this;
    final next = {...letters};
    final l = normalizeAnswer(letter);
    if (l.isEmpty) {
      next.remove((r, c));
    } else {
      next[(r, c)] = l.substring(l.length - 1);
    }
    return Crossword(puzzleId: puzzleId, words: words, letters: next);
  }

  Crossword cleared() => Crossword(puzzleId: puzzleId, words: words);

  String wordText(CrosswordWord w) => [for (final (r, c) in w.cells) letterAt(r, c)].join();

  bool isWordFilled(CrosswordWord w) => w.cells.every((rc) => letterAt(rc.$1, rc.$2).isNotEmpty);

  bool isWordSolved(CrosswordWord w) =>
      isWordFilled(w) && sha256Hex('$puzzleId:${w.index}:${wordText(w)}') == w.hash;

  /// Casillas de palabras ya resueltas (se bloquean y se pintan en verde).
  Set<(int, int)> get lockedCells => {
    for (final w in words)
      if (isWordSolved(w)) ...w.cells,
  };

  bool get isSolved => words.every(isWordSolved);

  List<String> answers() => [for (final w in words) wordText(w)];

  /// Siguiente casilla de [w] tras (r, c), saltando las ya resueltas; null al final.
  (int, int)? nextCell(CrosswordWord w, (int, int) from) {
    final cells = w.cells;
    final locked = lockedCells;
    for (var k = cells.indexOf(from) + 1; k < cells.length; k++) {
      if (!locked.contains(cells[k])) return cells[k];
    }
    return null;
  }

  (int, int)? previousCell(CrosswordWord w, (int, int) from) {
    final cells = w.cells;
    final k = cells.indexOf(from);
    return k > 0 ? cells[k - 1] : null;
  }

  /// Primera palabra sin resolver después de [w] (para avanzar al terminar una).
  CrosswordWord? nextUnsolved(CrosswordWord w) {
    for (var k = 1; k <= words.length; k++) {
      final c = words[(w.index + k) % words.length];
      if (!isWordSolved(c)) return c;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
    'letters': {for (final e in letters.entries) '${e.key.$1},${e.key.$2}': e.value},
  };

  Crossword restore(Map<String, dynamic> j) {
    final raw = j['letters'];
    if (raw is! Map) return this;
    final out = <(int, int), String>{};
    for (final e in raw.entries) {
      final p = '${e.key}'.split(',');
      if (p.length != 2) continue;
      final r = int.tryParse(p[0]);
      final c = int.tryParse(p[1]);
      if (r != null && c != null && isCell(r, c) && e.value is String) {
        out[(r, c)] = e.value as String;
      }
    }
    return Crossword(puzzleId: puzzleId, words: words, letters: out);
  }
}
