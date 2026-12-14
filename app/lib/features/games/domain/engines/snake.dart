import 'dart:math' as math;

import 'package:icex_atlas/features/games/domain/engines/common.dart';

enum SnakeDir {
  up(0, -1),
  down(0, 1),
  left(-1, 0),
  right(1, 0);

  const SnakeDir(this.dx, this.dy);

  final int dx;
  final int dy;

  bool isOpposite(SnakeDir o) => dx == -o.dx && dy == -o.dy;
}

/// «Serpiente» clásica: come para crecer y no choques con los bordes, los obstáculos ni
/// contigo. El tablero y la comida salen de la semilla del día (la misma para todos). Se puede jugar las veces que se quiera: cuenta la mejor partida.
///
/// Motor mutable a propósito: avanza 5–11 veces por segundo y la interfaz repinta con un
/// CustomPainter; crear listas nuevas en cada paso no aporta nada aquí.
class SnakeGame {
  SnakeGame({required this.cols, required this.rows, required this.seed, int mapa = 0})
    : obstacles = Set.unmodifiable(obstaclesFor(mapa, cols, rows)) {
    reset();
  }

  factory SnakeGame.fromJson(Map<String, dynamic> c) => SnakeGame(
    cols: (c['cols'] as num).toInt(),
    rows: (c['rows'] as num).toInt(),
    seed: (c['seed'] as num).toInt(),
    mapa: (c['mapa'] as num?)?.toInt() ?? 0,
  );

  final int cols;
  final int rows;
  final int seed;
  final Set<int> obstacles;

  late SeededRandom _rng;
  final List<int> body = []; // cabeza primero
  final List<SnakeDir> _queue = [];
  SnakeDir dir = SnakeDir.up;
  int food = -1;
  int score = 0;
  int steps = 0;
  bool alive = true;

  int get head => body.first;

  /// Tablero del día: libre, dos barras, esquinas o cruz con huecos.
  static Set<int> obstaclesFor(int mapa, int cols, int rows) {
    final out = <int>{};
    void at(int x, int y) {
      if (x >= 0 && y >= 0 && x < cols && y < rows) out.add(y * cols + x);
    }

    switch (mapa % 4) {
      case 1:
        // Dos barras con un paso en el centro.
        for (var x = 3; x < cols - 3; x++) {
          if ((x - cols ~/ 2).abs() <= 1) continue;
          at(x, rows ~/ 4);
          at(x, rows - 1 - rows ~/ 4);
        }
      case 2:
        for (var k = 0; k < 3; k++) {
          at(2 + k, 2);
          at(2, 2 + k);
          at(cols - 3 - k, 2);
          at(cols - 3, 2 + k);
          at(2 + k, rows - 3);
          at(2, rows - 3 - k);
          at(cols - 3 - k, rows - 3);
          at(cols - 3, rows - 3 - k);
        }
      case 3:
        final cx = cols ~/ 2;
        final cy = rows ~/ 2;
        // Brazos de una cruz sin el centro ni el brazo inferior (por ahí se sale).
        for (var d = 2; d <= 4; d++) {
          at(cx - d, cy);
          at(cx + d, cy);
          at(cx, cy - d - 1);
        }
      default:
        break;
    }
    return out;
  }

  void reset() {
    _rng = SeededRandom(seed);
    body
      ..clear()
      ..addAll([for (var k = 0; k < 3; k++) (rows - 3 + k) * cols + cols ~/ 2]);
    // La salida (columna central, de abajo arriba) está libre en todos los mapas.
    _queue.clear();
    dir = SnakeDir.up;
    score = 0;
    steps = 0;
    alive = true;
    _placeFood();
  }

  void _placeFood() {
    final free = cols * rows - body.length - obstacles.length;
    if (free <= 0) {
      food = -1;
      return;
    }
    // La n-ésima casilla libre según la semilla del día.
    var n = _rng.nextInt(free);
    for (var i = 0; i < cols * rows; i++) {
      if (body.contains(i) || obstacles.contains(i)) continue;
      if (n-- == 0) {
        food = i;
        return;
      }
    }
  }

  /// Cambia de dirección (se encolan hasta dos giros rápidos; no se puede dar media vuelta).
  void turn(SnakeDir d) {
    final last = _queue.isEmpty ? dir : _queue.last;
    if (d == last || d.isOpposite(last) || _queue.length >= 2) return;
    _queue.add(d);
  }

  /// Un paso. Devuelve true si ha comido.
  bool tick() {
    if (!alive) return false;
    if (_queue.isNotEmpty) dir = _queue.removeAt(0);
    steps++;
    final x = head % cols + dir.dx;
    final y = head ~/ cols + dir.dy;
    final next = y * cols + x;
    final eating = next == food;
    // La cola se mueve a la vez que la cabeza, salvo al comer: chocar con ella es legal.
    final bodyHit = body.sublist(0, eating ? body.length : body.length - 1).contains(next);
    if (x < 0 || y < 0 || x >= cols || y >= rows || obstacles.contains(next) || bodyHit) {
      alive = false;
      return false;
    }
    body.insert(0, next);
    if (eating) {
      score++;
      _placeFood();
      return true;
    }
    body.removeLast();
    return false;
  }

  /// Ritmo: empieza ágil y acelera con cada pieza (mínimo 75 ms por paso). Antes empezaba en
  /// 180 ms y bajaba 4 ms por pieza: resultaba demasiado fácil.
  Duration get interval => Duration(milliseconds: math.max(75, 150 - score * 6));
}
