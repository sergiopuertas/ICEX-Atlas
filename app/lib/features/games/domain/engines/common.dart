import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Generador pseudoaleatorio determinista (mulberry32): la misma semilla da la misma
/// secuencia en cualquier dispositivo. Lo usan Memoria (orden de las cartas) y Serpiente
/// (posición de la comida), para que todos jueguen la misma partida del día.
class SeededRandom {
  SeededRandom(int seed) : _s = seed & _mask;

  static const _mask = 0xFFFFFFFF;
  int _s;

  static int _imul(int a, int b) => (a * b) & _mask;

  int nextUint32() {
    _s = (_s + 0x6D2B79F5) & _mask;
    var t = _s;
    t = _imul(t ^ (t >>> 15), t | 1);
    t = (t ^ (t + _imul(t ^ (t >>> 7), t | 61))) & _mask;
    return (t ^ (t >>> 14)) & _mask;
  }

  /// Entero en [0, max).
  int nextInt(int max) => nextUint32() % max;

  /// Fisher–Yates con esta secuencia.
  List<T> shuffled<T>(List<T> items) {
    final out = [...items];
    for (var i = out.length - 1; i > 0; i--) {
      final j = nextInt(i + 1);
      final tmp = out[i];
      out[i] = out[j];
      out[j] = tmp;
    }
    return out;
  }
}

/// Igual que `games.normalize_answer` en la base de datos y `normalize` del generador:
/// mayúsculas, sin tildes ni diéresis, Ñ conservada y espacios simples.
String normalizeAnswer(String s) {
  const from = 'áéíóúüàèìòùâêîôûäëïöÁÉÍÓÚÜÀÈÌÒÙÂÊÎÔÛÄËÏÖ';
  const to = 'aeiouuaeiouaeiouaeioAEIOUUAEIOUAEIOUAEIO';
  final b = StringBuffer();
  for (final r in s.trim().runes) {
    final ch = String.fromCharCode(r);
    final i = from.indexOf(ch);
    b.write(i >= 0 ? to[i] : ch);
  }
  return b.toString().toUpperCase().replaceAll(RegExp(r'\s+'), ' ');
}

/// SHA-256 en hexadecimal (mismo formato que `games.sha256`).
String sha256Hex(String s) => sha256.convert(utf8.encode(s)).toString();

/// «1:32», «12:05» o «1:02:03».
String formatDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$s' : '$m:$s';
}
