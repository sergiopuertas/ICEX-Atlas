import 'package:icex_atlas/features/games/domain/engines/common.dart';

class MemoryCard {
  const MemoryCard({required this.pairId, required this.isCountry, required this.label, this.flag});

  final String pairId;
  final bool isCountry;
  final String label;

  /// Bandera (emoji) en la carta del país.
  final String? flag;
}

/// «Memoria»: empareja cada país con su capital. Todos juegan con el mismo orden de cartas
/// del día (semilla). Puntúa por movimientos (cada pareja destapada cuenta uno).
class MemoryGame {
  MemoryGame({required this.cards, Set<int>? matched, List<int>? faceUp, this.moves = 0})
    : matched = Set.unmodifiable(matched ?? const <int>{}),
      faceUp = List.unmodifiable(faceUp ?? const <int>[]);

  factory MemoryGame.fromJson(Map<String, dynamic> c) {
    final pares = (c['pares'] as List).cast<Map<String, dynamic>>();
    final deck = <MemoryCard>[
      for (final p in pares) ...[
        MemoryCard(
          pairId: p['id'] as String,
          isCountry: true,
          label: p['pais'] as String,
          flag: p['bandera'] as String?,
        ),
        MemoryCard(pairId: p['id'] as String, isCountry: false, label: p['capital'] as String),
      ],
    ];
    return MemoryGame(cards: SeededRandom((c['seed'] as num).toInt()).shuffled(deck));
  }

  final List<MemoryCard> cards;
  final Set<int> matched;

  /// Cartas boca arriba sin emparejar (0, 1 o 2).
  final List<int> faceUp;
  final int moves;

  int get pairs => cards.length ~/ 2;

  bool get isSolved => matched.length == cards.length;

  bool isVisible(int i) => matched.contains(i) || faceUp.contains(i);

  /// Hay dos cartas destapadas que no son pareja (la interfaz las tapa tras un instante).
  bool get showingMismatch => faceUp.length == 2;

  MemoryGame flip(int i) {
    if (matched.contains(i) || faceUp.contains(i) || isSolved) return this;
    // Tocar otra carta mientras se ven dos sin pareja: se tapan y se destapa la nueva.
    final up = showingMismatch ? <int>[i] : [...faceUp, i];
    if (up.length < 2) return MemoryGame(cards: cards, matched: matched, faceUp: up, moves: moves);
    final a = cards[up[0]];
    final b = cards[up[1]];
    final isPair = a.pairId == b.pairId && a.isCountry != b.isCountry;
    return MemoryGame(
      cards: cards,
      matched: isPair ? {...matched, ...up} : matched,
      faceUp: isPair ? const [] : up,
      moves: moves + 1,
    );
  }

  MemoryGame hideMismatch() =>
      showingMismatch ? MemoryGame(cards: cards, matched: matched, moves: moves) : this;

  Map<String, dynamic> toJson() => {'matched': matched.toList(), 'moves': moves};

  MemoryGame restore(Map<String, dynamic> j) {
    final m = (j['matched'] as List?)?.cast<num>().map((e) => e.toInt()).toSet();
    if (m == null || m.any((i) => i < 0 || i >= cards.length)) return this;
    return MemoryGame(cards: cards, matched: m, moves: (j['moves'] as num?)?.toInt() ?? 0);
  }
}
