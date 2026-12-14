import 'package:icex_atlas/features/games/domain/engines/common.dart';

/// «¿Qué mercado es?»: adivina el país con pistas que se van revelando. Cada intento
/// fallido muestra la pista siguiente. La respuesta se comprueba con resúmenes SHA-256.
class MercadoGame {
  MercadoGame({
    required this.puzzleId,
    required this.pistas,
    required this.opciones,
    required this.hashes,
    List<String>? guesses,
  }) : guesses = List.unmodifiable(guesses ?? const []);

  factory MercadoGame.fromJson(String puzzleId, Map<String, dynamic> c) => MercadoGame(
    puzzleId: puzzleId,
    pistas: (c['pistas'] as List).cast<String>(),
    opciones: (c['opciones'] as List? ?? const []).cast<String>(),
    hashes: (c['hashes'] as List? ?? const []).cast<String>().toSet(),
  );

  final String puzzleId;
  final List<String> pistas;

  /// Países que se pueden elegir (autocompletar).
  final List<String> opciones;
  final Set<String> hashes;
  final List<String> guesses;

  int get maxIntentos => pistas.length;

  bool isCorrect(String guess) => hashes.contains(sha256Hex('$puzzleId:${normalizeAnswer(guess)}'));

  bool get solved => guesses.isNotEmpty && isCorrect(guesses.last);

  bool get failed => !solved && guesses.length >= maxIntentos;

  bool get finished => solved || failed;

  /// Pistas visibles: una más por cada fallo (todas al terminar).
  int get revealed => finished ? pistas.length : (guesses.length + 1).clamp(1, pistas.length);

  /// Pistas que se han necesitado (1 = acierto a la primera). Es lo que puntúa.
  int get hintsUsed => guesses.length;

  bool alreadyTried(String guess) =>
      guesses.any((g) => normalizeAnswer(g) == normalizeAnswer(guess));

  MercadoGame guess(String g) {
    if (finished || g.trim().isEmpty || alreadyTried(g)) return this;
    return MercadoGame(
      puzzleId: puzzleId,
      pistas: pistas,
      opciones: opciones,
      hashes: hashes,
      guesses: [...guesses, g.trim()],
    );
  }

  /// Sugerencias para lo escrito (sin tildes ni mayúsculas), sin repetir intentos.
  List<String> suggestions(String query, {int limit = 6}) {
    final q = normalizeAnswer(query);
    if (q.isEmpty) return const [];
    final starts = <String>[];
    final contains = <String>[];
    for (final o in opciones) {
      if (alreadyTried(o)) continue;
      final n = normalizeAnswer(o);
      if (n.startsWith(q)) {
        starts.add(o);
      } else if (n.contains(q)) {
        contains.add(o);
      }
    }
    return [...starts, ...contains].take(limit).toList();
  }

  Map<String, dynamic> toJson() => {'guesses': guesses};

  MercadoGame restore(Map<String, dynamic> j) {
    final g = (j['guesses'] as List?)?.cast<String>();
    if (g == null) return this;
    return MercadoGame(
      puzzleId: puzzleId,
      pistas: pistas,
      opciones: opciones,
      hashes: hashes,
      guesses: g.take(pistas.length).toList(),
    );
  }
}
