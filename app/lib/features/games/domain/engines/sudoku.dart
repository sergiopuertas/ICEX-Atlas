/// Sudoku 6×6 (cajas de 2×3) o 9×9 (cajas de 3×3) con solución única: un tablero lleno
/// que cumple las reglas es la solución.
class SudokuBoard {
  SudokuBoard({
    required this.size,
    required this.boxRows,
    required this.boxCols,
    required this.givens,
    List<int>? values,
    List<Set<int>>? notes,
  }) : values = List.unmodifiable(values ?? givens),
       notes = List.unmodifiable(notes ?? List.generate(size * size, (_) => const <int>{}));

  factory SudokuBoard.fromJson(Map<String, dynamic> c) {
    final size = (c['size'] as num).toInt();
    return SudokuBoard(
      size: size,
      boxRows: (c['box_rows'] as num).toInt(),
      boxCols: (c['box_cols'] as num).toInt(),
      givens: [for (final ch in (c['givens'] as String).split('')) int.parse(ch)],
    );
  }

  final int size;
  final int boxRows;
  final int boxCols;

  /// 0 = casilla vacía.
  final List<int> givens;
  final List<int> values;

  /// Notas a lápiz (candidatos) por casilla.
  final List<Set<int>> notes;

  bool isGiven(int i) => givens[i] != 0;

  SudokuBoard _copy({List<int>? values, List<Set<int>>? notes}) => SudokuBoard(
    size: size,
    boxRows: boxRows,
    boxCols: boxCols,
    givens: givens,
    values: values ?? this.values,
    notes: notes ?? this.notes,
  );

  /// Escribe un número (o lo borra con 0). Al escribir, quita esa nota de su fila,
  /// columna y caja: ayuda que esperan los jugadores de sudoku.
  SudokuBoard put(int i, int v) {
    if (isGiven(i) || values[i] == v) return this;
    final nv = [...values]..[i] = v;
    final nn = [...notes]..[i] = const <int>{};
    if (v != 0) {
      for (final j in peers(i)) {
        if (nn[j].contains(v)) nn[j] = {...nn[j]}..remove(v);
      }
    }
    return _copy(values: nv, notes: nn);
  }

  SudokuBoard toggleNote(int i, int v) {
    if (isGiven(i) || values[i] != 0) return this;
    final set = {...notes[i]};
    if (!set.remove(v)) set.add(v);
    return _copy(notes: [...notes]..[i] = set);
  }

  SudokuBoard cleared() =>
      SudokuBoard(size: size, boxRows: boxRows, boxCols: boxCols, givens: givens);

  int boxOf(int i) {
    final r = i ~/ size;
    final c = i % size;
    return (r ~/ boxRows) * (size ~/ boxCols) + c ~/ boxCols;
  }

  /// Casillas que comparten fila, columna o caja con [i].
  Iterable<int> peers(int i) sync* {
    final r = i ~/ size;
    final c = i % size;
    final b = boxOf(i);
    for (var j = 0; j < size * size; j++) {
      if (j != i && (j ~/ size == r || j % size == c || boxOf(j) == b)) yield j;
    }
  }

  /// Casillas con un número repetido en su fila, columna o caja.
  Set<int> conflicts() {
    final bad = <int>{};
    for (var i = 0; i < values.length; i++) {
      final v = values[i];
      if (v == 0) continue;
      for (final j in peers(i)) {
        if (values[j] == v) bad.add(i);
      }
    }
    return bad;
  }

  bool get isFull => !values.contains(0);

  bool get isSolved => isFull && conflicts().isEmpty;

  /// Cuántas veces aparece ya cada número (para atenuar los que están completos).
  Map<int, int> get counts {
    final m = <int, int>{};
    for (final v in values) {
      if (v != 0) m[v] = (m[v] ?? 0) + 1;
    }
    return m;
  }

  String gridString() => values.join();

  Map<String, dynamic> toJson() => {
    'values': values,
    'notes': [for (final n in notes) n.toList()],
  };

  SudokuBoard restore(Map<String, dynamic> j) {
    final v = (j['values'] as List?)?.cast<num>();
    final n = (j['notes'] as List?)?.cast<List<dynamic>>();
    if (v == null || v.length != size * size) return this;
    final values = [
      for (var i = 0; i < v.length; i++)
        if (isGiven(i)) givens[i] else v[i].toInt(),
    ];
    return _copy(
      values: values,
      notes: n == null || n.length != size * size
          ? null
          : [for (final x in n) x.cast<num>().map((e) => e.toInt()).toSet()],
    );
  }
}
