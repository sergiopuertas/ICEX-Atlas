/// «Sedes»: coloca una Oficina Comercial por fila, por columna y por región (color), sin
/// que dos se toquen, ni siquiera en diagonal. El tablero tiene solución única, así que una
/// colocación que cumple las reglas es la solución.
enum SedesMark { empty, cross, sede }

class SedesBoard {
  SedesBoard({required this.size, required this.regions, List<SedesMark>? marks})
    : assert(regions.length == size * size, 'regiones de $size×$size'),
      marks = List.unmodifiable(marks ?? List.filled(size * size, SedesMark.empty));

  factory SedesBoard.fromJson(Map<String, dynamic> contenido) =>
      SedesBoard(size: (contenido['size'] as num).toInt(), regions: contenido['regions'] as String);

  final int size;

  /// Una letra por casilla (a, b, c…): la región a la que pertenece.
  final String regions;
  final List<SedesMark> marks;

  int index(int row, int col) => row * size + col;

  int regionAt(int i) => regions.codeUnitAt(i) - 97;

  SedesMark markAt(int i) => marks[i];

  /// Toque: vacía → ✕ → sede → vacía (como en los juegos de lógica habituales).
  SedesBoard cycle(int i) => set(i, switch (marks[i]) {
    SedesMark.empty => SedesMark.cross,
    SedesMark.cross => SedesMark.sede,
    SedesMark.sede => SedesMark.empty,
  });

  SedesBoard set(int i, SedesMark m) {
    if (marks[i] == m) return this;
    final next = [...marks];
    next[i] = m;
    return SedesBoard(size: size, regions: regions, marks: next);
  }

  /// Arrastrar el dedo marca ✕ solo en casillas vacías (no borra sedes).
  SedesBoard crossIfEmpty(int i) => marks[i] == SedesMark.empty ? set(i, SedesMark.cross) : this;

  SedesBoard cleared() => SedesBoard(size: size, regions: regions);

  Iterable<int> get sedes sync* {
    for (var i = 0; i < marks.length; i++) {
      if (marks[i] == SedesMark.sede) yield i;
    }
  }

  /// Sedes que incumplen alguna regla (misma fila, columna o región, o se tocan).
  Set<int> conflicts() {
    final list = sedes.toList();
    final bad = <int>{};
    for (var a = 0; a < list.length; a++) {
      for (var b = a + 1; b < list.length; b++) {
        final i = list[a];
        final j = list[b];
        final ri = i ~/ size;
        final ci = i % size;
        final rj = j ~/ size;
        final cj = j % size;
        final clash =
            ri == rj ||
            ci == cj ||
            regionAt(i) == regionAt(j) ||
            ((ri - rj).abs() <= 1 && (ci - cj).abs() <= 1);
        if (clash) bad.addAll([i, j]);
      }
    }
    return bad;
  }

  /// Regiones que ya tienen su sede (para atenuarlas en el tablero).
  Set<int> get completedRegions => {for (final i in sedes) regionAt(i)};

  bool get isSolved => sedes.length == size && conflicts().isEmpty;

  /// Columna de la sede de cada fila (formato que valida el servidor).
  List<int> answer() {
    final out = List.filled(size, -1);
    for (final i in sedes) {
      out[i ~/ size] = i % size;
    }
    return out;
  }

  Map<String, dynamic> toJson() => {'marks': marks.map((m) => m.index).toList()};

  SedesBoard restore(Map<String, dynamic> j) {
    final raw = (j['marks'] as List?)?.cast<num>();
    if (raw == null || raw.length != size * size) return this;
    return SedesBoard(
      size: size,
      regions: regions,
      marks: [for (final m in raw) SedesMark.values[m.toInt().clamp(0, 2)]],
    );
  }
}
