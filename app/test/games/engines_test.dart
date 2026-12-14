import 'package:flutter_test/flutter_test.dart';
import 'package:icex_atlas/features/games/domain/engines/common.dart';
import 'package:icex_atlas/features/games/domain/engines/crossword.dart';
import 'package:icex_atlas/features/games/domain/engines/memory.dart';
import 'package:icex_atlas/features/games/domain/engines/mercado.dart';
import 'package:icex_atlas/features/games/domain/engines/sedes.dart';
import 'package:icex_atlas/features/games/domain/engines/snake.dart';
import 'package:icex_atlas/features/games/domain/engines/sudoku.dart';

import 'fixtures.dart';

void main() {
  group('común', () {
    test('SeededRandom es determinista y baraja sin perder elementos', () {
      final a = SeededRandom(42);
      final b = SeededRandom(42);
      final xs = [for (var i = 0; i < 5; i++) a.nextUint32()];
      expect(xs, [for (var i = 0; i < 5; i++) b.nextUint32()]);
      expect(xs.toSet(), hasLength(5));
      expect(xs.every((x) => x >= 0 && x <= 0xFFFFFFFF), isTrue);
      final items = List.generate(20, (i) => i);
      final s1 = SeededRandom(7).shuffled(items);
      expect(s1, SeededRandom(7).shuffled(items));
      expect(s1, isNot(items));
      expect(s1.toSet(), items.toSet());
      expect(SeededRandom(9).nextInt(3), inInclusiveRange(0, 2));
    });

    test('normalizeAnswer quita tildes, espacios sobrantes y pasa a mayúsculas', () {
      expect(normalizeAnswer('  Japón '), 'JAPON');
      expect(normalizeAnswer('emiratos   árabes unidos'), 'EMIRATOS ARABES UNIDOS');
      expect(normalizeAnswer('España'), 'ESPAÑA');
      expect(normalizeAnswer('Ü'), 'U');
    });

    test('sha256Hex y formatDuration', () {
      expect(sha256Hex('abc'), 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
      expect(formatDuration(const Duration(seconds: 7)), '0:07');
      expect(formatDuration(const Duration(minutes: 3, seconds: 45)), '3:45');
      expect(formatDuration(const Duration(hours: 1, minutes: 2, seconds: 3)), '1:02:03');
    });
  });

  group('Sedes', () {
    final c = contenido('sedes');
    final queens = (solucion('sedes')['queens'] as List).cast<int>();

    SedesBoard solved() {
      var b = SedesBoard.fromJson(c);
      for (var r = 0; r < b.size; r++) {
        b = b.set(b.index(r, queens[r]), SedesMark.sede);
      }
      return b;
    }

    test('la solución del servidor cumple las reglas y se envía igual', () {
      final b = solved();
      expect(b.conflicts(), isEmpty);
      expect(b.isSolved, isTrue);
      expect(b.answer(), queens);
      expect(b.completedRegions, hasLength(b.size));
    });

    test('toque: vacía → ✕ → sede → vacía; arrastrar solo marca vacías', () {
      final b = SedesBoard.fromJson(c);
      final b1 = b.cycle(0);
      expect(b1.markAt(0), SedesMark.cross);
      final b2 = b1.cycle(0);
      expect(b2.markAt(0), SedesMark.sede);
      expect(b2.cycle(0).markAt(0), SedesMark.empty);
      expect(b2.crossIfEmpty(0).markAt(0), SedesMark.sede);
      expect(b.crossIfEmpty(1).markAt(1), SedesMark.cross);
      expect(identical(b.set(0, SedesMark.empty), b), isTrue);
      expect(b2.cleared().sedes, isEmpty);
    });

    test('dos sedes que se tocan en diagonal o comparten fila son conflicto', () {
      final b = SedesBoard.fromJson(c);
      final diag = b.set(b.index(0, 0), SedesMark.sede).set(b.index(1, 1), SedesMark.sede);
      expect(diag.conflicts(), {b.index(0, 0), b.index(1, 1)});
      final row = b.set(b.index(2, 0), SedesMark.sede).set(b.index(2, 5), SedesMark.sede);
      expect(row.conflicts(), hasLength(2));
      expect(row.isSolved, isFalse);
    });

    test('se guarda y se retoma; un guardado roto se ignora', () {
      final b = solved().cycle(1);
      final restored = SedesBoard.fromJson(c).restore(b.toJson());
      expect(restored.marks, b.marks);
      final empty = SedesBoard.fromJson(c);
      expect(
        empty.restore({
          'marks': [1, 2],
        }).marks,
        empty.marks,
      );
      expect(empty.restore(const {}).marks, empty.marks);
    });
  });

  group('Sudoku', () {
    final c = contenido('sudoku');
    final grid = solucion('sudoku')['grid'] as String;

    test('rellenar con la solución lo resuelve', () {
      var b = SudokuBoard.fromJson(c);
      expect(b.isFull, isFalse);
      for (var i = 0; i < grid.length; i++) {
        b = b.put(i, int.parse(grid[i]));
      }
      expect(b.isSolved, isTrue);
      expect(b.gridString(), grid);
      expect(b.counts.values.every((n) => n == b.size), isTrue);
    });

    test('las pistas no se pueden cambiar y los repetidos se marcan', () {
      final b = SudokuBoard.fromJson(c);
      final given = b.givens.indexWhere((v) => v != 0);
      expect(identical(b.put(given, 1), b), isTrue);
      final empty = b.givens.indexOf(0);
      final peerGiven = b.peers(empty).firstWhere(b.isGiven);
      final bad = b.put(empty, b.givens[peerGiven]);
      expect(bad.conflicts(), containsAll([empty, peerGiven]));
      expect(bad.put(empty, 0).conflicts(), isEmpty);
    });

    test('notas: se alternan y al escribir se quitan de fila, columna y caja', () {
      final b = SudokuBoard.fromJson(c);
      final empties = [
        for (var i = 0; i < b.size * b.size; i++)
          if (!b.isGiven(i)) i,
      ];
      final a = empties.first;
      final peer = b.peers(a).firstWhere((j) => !b.isGiven(j));
      var n = b.toggleNote(peer, 5).toggleNote(peer, 6);
      expect(n.notes[peer], {5, 6});
      n = n.toggleNote(peer, 6);
      expect(n.notes[peer], {5});
      n = n.put(a, 5);
      expect(n.notes[peer], isEmpty);
      expect(identical(n.toggleNote(a, 1), n), isTrue, reason: 'casilla con número');
    });

    test('cajas de 6×6 (2×3) y guardado', () {
      final six = SudokuBoard(size: 6, boxRows: 2, boxCols: 3, givens: List.filled(36, 0));
      expect(six.boxOf(0), 0);
      expect(six.boxOf(3), 1);
      expect(six.boxOf(6 * 2), 2);
      expect(six.peers(0).length, 5 + 5 + 2);
      final b = SudokuBoard.fromJson(c);
      final i = b.givens.indexOf(0);
      final saved = b.put(i, 3).toggleNote(b.givens.lastIndexOf(0), 2).toJson();
      final r = b.restore(saved);
      expect(r.values[i], 3);
      expect(r.notes[b.givens.lastIndexOf(0)], {2});
      expect(
        b.restore({
          'values': [1],
        }).values,
        b.values,
      );
      expect(r.cleared().values, b.givens);
    });
  });

  group('Crucigrama', () {
    final id = puzzleId('crucigrama');
    final c = contenido('crucigrama');
    final answers = (solucion('crucigrama')['answers'] as List).cast<String>();

    Crossword fill(Crossword x, CrosswordWord w, String text) {
      var out = x;
      for (var k = 0; k < w.length; k++) {
        final (r, col) = w.cells[k];
        out = out.withLetter(r, col, text[k]);
      }
      return out;
    }

    test('las palabras se comprueban por hash sin conocer la respuesta', () {
      var x = Crossword.fromJson(id, c);
      expect(x.words, hasLength(answers.length));
      for (final w in x.words) {
        x = fill(x, w, answers[w.index]);
      }
      expect(x.isSolved, isTrue);
      expect(x.answers(), answers);
      expect(x.nextUnsolved(x.words.first), isNull);
    });

    test('una palabra mal escrita no se da por buena y no se bloquea', () {
      final x0 = Crossword.fromJson(id, c);
      final w = x0.words.first;
      final wrong = fill(x0, w, 'X' * w.length);
      expect(wrong.isWordFilled(w), isTrue);
      expect(wrong.isWordSolved(w), isFalse);
      expect(wrong.lockedCells, isEmpty);
      final right = fill(x0, w, answers[0]);
      expect(right.lockedCells, containsAll(w.cells));
      expect(right.nextUnsolved(w), isNot(w));
    });

    test('navegación, numeración y recorte del tablero', () {
      final x = Crossword.fromJson(id, c);
      final w = x.words.first;
      expect(x.numberAt(w.row, w.col), w.number);
      expect(x.wordsAt(w.row, w.col), contains(w.index));
      expect(x.isCell(-1, -1), isFalse);
      expect(x.nextCell(w, w.cells.first), w.cells[1]);
      expect(x.nextCell(w, w.cells.last), isNull);
      expect(x.previousCell(w, w.cells[1]), w.cells.first);
      expect(x.previousCell(w, w.cells.first), isNull);
      expect(x.rows, greaterThan(0));
      expect(x.cols, lessThanOrEqualTo(8));
      expect(identical(x.withLetter(-1, -1, 'A'), x), isTrue);
    });

    test('letras: minúscula y con tilde se normalizan; vacío borra', () {
      final x = Crossword.fromJson(id, c);
      final (r, col) = x.words.first.cells.first;
      final a = x.withLetter(r, col, 'é');
      expect(a.letterAt(r, col), 'E');
      expect(a.withLetter(r, col, '').letterAt(r, col), '');
      final restored = x.restore(a.toJson());
      expect(restored.letterAt(r, col), 'E');
      expect(x.restore({'letters': 'roto'}).letters, isEmpty);
      expect(
        x.restore({
          'letters': {'99,99': 'A', 'x': 'B'},
        }).letters,
        isEmpty,
      );
      expect(a.cleared().letters, isEmpty);
    });
  });

  group('¿Qué mercado es?', () {
    final id = puzzleId('mercado');
    final c = contenido('mercado');
    final nombre = solucion('mercado')['nombre'] as String;

    test('acierto sin tildes ni mayúsculas', () {
      final g = MercadoGame.fromJson(id, c);
      expect(g.revealed, 1);
      final ok = g.guess(nombre.toLowerCase());
      expect(ok.solved, isTrue);
      expect(ok.finished, isTrue);
      expect(ok.hintsUsed, 1);
      expect(ok.revealed, g.pistas.length);
      expect(identical(ok.guess('Otro'), ok), isTrue, reason: 'terminado');
    });

    test('cada fallo desvela una pista; sin intentos, se pierde', () {
      var g = MercadoGame.fromJson(id, c);
      final wrong = g.opciones.where((o) => !g.isCorrect(o)).take(g.maxIntentos).toList();
      g = g.guess(wrong[0]);
      expect(g.revealed, 2);
      expect(identical(g.guess(wrong[0].toUpperCase()), g), isTrue, reason: 'repetido');
      expect(identical(g.guess('  '), g), isTrue);
      for (final w in wrong.skip(1)) {
        g = g.guess(w);
      }
      expect(g.failed, isTrue);
      expect(g.solved, isFalse);
      final restored = MercadoGame.fromJson(id, c).restore(g.toJson());
      expect(restored.guesses, g.guesses);
      expect(MercadoGame.fromJson(id, c).restore(const {}).guesses, isEmpty);
    });

    test('sugerencias: primero las que empiezan por lo escrito, sin repetir intentos', () {
      final g = MercadoGame.fromJson(id, c);
      final s = g.suggestions('ar');
      expect(s.first, startsWith('Ar'));
      expect(g.suggestions(''), isEmpty);
      final tried = g.guess(s.first);
      expect(tried.suggestions('ar'), isNot(contains(s.first)));
      expect(g.suggestions('a', limit: 3), hasLength(3));
      expect(g.suggestions('UNID'), contains('Estados Unidos'));
    });
  });

  group('Memoria', () {
    final c = contenido('memoria');

    (int, int) pairOf(MemoryGame g, int i) {
      final j = [
        for (var k = 0; k < g.cards.length; k++)
          if (k != i && g.cards[k].pairId == g.cards[i].pairId) k,
      ].single;
      return (i, j);
    }

    test('el mazo es el mismo para todos (semilla del día)', () {
      final a = MemoryGame.fromJson(c);
      final b = MemoryGame.fromJson(c);
      expect([for (final x in a.cards) x.label], [for (final x in b.cards) x.label]);
      expect(a.pairs, (c['pares'] as List).length);
      expect(a.cards.where((x) => x.isCountry && x.flag != null), hasLength(a.pairs));
    });

    test('pareja país–capital se queda; si no, se tapan', () {
      var g = MemoryGame.fromJson(c);
      final (i, j) = pairOf(g, 0);
      g = g.flip(i);
      expect(g.isVisible(i), isTrue);
      expect(g.moves, 0);
      g = g.flip(j);
      expect(g.matched, {i, j});
      expect(g.moves, 1);
      expect(identical(g.flip(i), g), isTrue);

      final k = [for (var x = 0; x < g.cards.length; x++) x]
          .firstWhere((x) => !g.matched.contains(x));
      final other = [for (var x = 0; x < g.cards.length; x++) x]
          .firstWhere((x) => !g.matched.contains(x) && g.cards[x].pairId != g.cards[k].pairId);
      g = g.flip(k).flip(other);
      expect(g.showingMismatch, isTrue);
      expect(g.hideMismatch().faceUp, isEmpty);
      // Tocar una tercera carta tapa las dos anteriores.
      final third = [for (var x = 0; x < g.cards.length; x++) x]
          .firstWhere((x) => !g.matched.contains(x) && x != k && x != other);
      expect(g.flip(third).faceUp, [third]);
    });

    test('resolverlo todo; guardado y retomado', () {
      var g = MemoryGame.fromJson(c);
      final done = <int>{};
      for (var i = 0; i < g.cards.length; i++) {
        if (done.contains(i)) continue;
        final (a, b) = pairOf(g, i);
        g = g.flip(a).flip(b);
        done.addAll([a, b]);
      }
      expect(g.isSolved, isTrue);
      expect(g.moves, g.pairs);
      final r = MemoryGame.fromJson(c).restore(g.toJson());
      expect(r.isSolved, isTrue);
      expect(r.moves, g.moves);
      expect(
        MemoryGame.fromJson(c).restore({
          'matched': [999],
        }).matched,
        isEmpty,
      );
    });
  });

  group('Serpiente', () {
    test('sale de abajo hacia arriba y la comida es la misma para todos', () {
      final g = SnakeGame.fromJson(contenido('serpiente'));
      final h = SnakeGame.fromJson(contenido('serpiente'));
      expect(g.food, h.food);
      expect(g.body, hasLength(3));
      expect(g.head ~/ g.cols, g.rows - 3);
      expect(g.dir, SnakeDir.up);
      expect(g.interval, const Duration(milliseconds: 150));
    });

    test('el arranque está despejado en los cuatro mapas', () {
      for (var mapa = 0; mapa < 4; mapa++) {
        final g = SnakeGame(cols: 15, rows: 19, seed: 1, mapa: mapa);
        // Desde la salida hasta el centro: hay tiempo de sobra para girar.
        for (var y = g.rows ~/ 2; y < g.rows; y++) {
          expect(g.obstacles.contains(y * g.cols + g.cols ~/ 2), isFalse, reason: 'mapa $mapa');
        }
        expect(g.obstacles.intersection(g.body.toSet()), isEmpty);
        expect(g.obstacles.contains(g.food), isFalse);
      }
      expect(SnakeGame.obstaclesFor(0, 15, 19), isEmpty);
      expect(SnakeGame.obstaclesFor(2, 15, 19), isNotEmpty);
    });

    test('comer crece y acelera; no se puede dar media vuelta', () {
      final g = SnakeGame(cols: 15, rows: 19, seed: 3)..food = -1;
      g.food = g.head - g.cols;
      expect(g.tick(), isTrue);
      expect(g.score, 1);
      expect(g.body, hasLength(4));
      expect(g.interval, const Duration(milliseconds: 144));
      expect((SnakeGame(cols: 15, rows: 19, seed: 3)..score = 30).interval.inMilliseconds, 75);
      g
        ..turn(SnakeDir.down)
        ..turn(SnakeDir.up)
        ..food = -1
        ..tick();
      expect(g.dir, SnakeDir.up);
    });

    test('se encolan como mucho dos giros; chocar con la pared termina', () {
      final g = SnakeGame(cols: 15, rows: 19, seed: 3)
        ..turn(SnakeDir.left)
        ..turn(SnakeDir.up)
        ..turn(SnakeDir.right)
        ..food = -1
        ..tick();
      expect(g.dir, SnakeDir.left);
      g.tick();
      expect(g.dir, SnakeDir.up);
      g.tick();
      expect(g.dir, SnakeDir.up, reason: 'el tercer giro se descartó');
      g.turn(SnakeDir.left);
      var guard = 0;
      while (g.alive && guard++ < 50) {
        g
          ..food = -1
          ..tick();
      }
      expect(g.alive, isFalse);
      expect(g.tick(), isFalse);
      g.reset();
      expect(g.alive, isTrue);
      expect(g.score, 0);
    });

    test('chocar consigo misma termina', () {
      final g = SnakeGame(cols: 15, rows: 19, seed: 3);
      // Crece hasta 5 y gira en cuadrado.
      for (var k = 0; k < 2; k++) {
        g.food = g.head - g.cols;
        g.tick();
      }
      expect(g.body, hasLength(5));
      g
        ..food = -1
        ..turn(SnakeDir.left)
        ..tick()
        ..turn(SnakeDir.down)
        ..tick()
        ..turn(SnakeDir.right)
        ..tick();
      expect(g.alive, isFalse);
      expect(SnakeDir.up.isOpposite(SnakeDir.down), isTrue);
    });
  });
}
