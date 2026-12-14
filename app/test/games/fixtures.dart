import 'dart:convert';
import 'dart:io';

/// Pasatiempos reales generados por `games.ensure_day` (banco determinista), con su
/// solución: `fixtures/daily.json` = { juego: { id, numero, contenido, solucion } }.
final Map<String, dynamic> daily = Map<String, dynamic>.from(
  jsonDecode(File('test/games/fixtures/daily.json').readAsStringSync()) as Map,
);

Map<String, dynamic> puzzle(String juego) => Map<String, dynamic>.from(daily[juego] as Map);

Map<String, dynamic> contenido(String juego) =>
    Map<String, dynamic>.from(puzzle(juego)['contenido'] as Map);

Map<String, dynamic> solucion(String juego) =>
    Map<String, dynamic>.from(puzzle(juego)['solucion'] as Map);

String puzzleId(String juego) => puzzle(juego)['id'] as String;

/// Respuesta de `games_today` con los seis juegos.
Map<String, dynamic> todayJson({
  Map<String, Map<String, dynamic>> results = const {},
  Map<String, List<Map<String, dynamic>>> retos = const {},
  int racha = 0,
  Map<String, dynamic>? ajustes,
  List<Map<String, dynamic>>? misiones,
  int seguidos = 0,
}) => {
  'fecha': '2026-12-12',
  'racha': racha,
  'racha_max': racha,
  'ajustes':
      ajustes ?? {'mostrar_en_ranking': true, 'mostrar_misiones': true, 'mostrar_en_inicio': true},
  'misiones':
      misiones ??
      [
        {
          'code': 'seguir_3',
          'titulo': 'Amplía tu red',
          'descripcion': 'Sigue a 3 alumni nuevos',
          'objetivo': 3,
          'progreso': 1,
          'social': true,
          'icono': 'person_add',
          'completada': false,
        },
        {
          'code': 'jugar_5',
          'titulo': 'Constancia',
          'descripcion': 'Completa 5 pasatiempos esta semana',
          'objetivo': 5,
          'progreso': 5,
          'social': false,
          'icono': 'extension',
          'completada': true,
        },
      ],
  'juegos': [
    for (final j in ['sedes', 'crucigrama', 'sudoku', 'mercado', 'memoria', 'serpiente'])
      {
        'id': puzzleId(j),
        'juego': j,
        'fecha': '2026-12-12',
        'numero': puzzle(j)['numero'],
        'tematica': j == 'sedes' || j == 'mercado' || j == 'memoria',
        'dificultad': 2,
        'contenido': contenido(j),
        'mi_resultado': results[j],
        'seguidos_jugado': seguidos,
        'seguidos_muestra': const <Object>[],
        'retos': retos[j] ?? const <Object>[],
      },
  ],
};
