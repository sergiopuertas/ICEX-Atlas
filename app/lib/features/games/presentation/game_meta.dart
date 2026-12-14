import 'package:flutter/material.dart';
import 'package:icex_atlas/features/games/domain/daily_games.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';

/// Nombre, lema, ayuda, icono y color de cada pasatiempo. Colores de la familia ICEX
/// (rojo, amarillo, tierra) con contraste AA para el icono blanco.
extension GameKindUi on GameKind {
  String title(AppLocalizations l) => switch (this) {
    GameKind.sedes => l.gameSedes,
    GameKind.crucigrama => l.gameCrucigrama,
    GameKind.sudoku => l.gameSudoku,
    GameKind.mercado => l.gameMercado,
    GameKind.memoria => l.gameMemoria,
    GameKind.serpiente => l.gameSerpiente,
  };

  String tagline(AppLocalizations l) => switch (this) {
    GameKind.sedes => l.gameSedesTagline,
    GameKind.crucigrama => l.gameCrucigramaTagline,
    GameKind.sudoku => l.gameSudokuTagline,
    GameKind.mercado => l.gameMercadoTagline,
    GameKind.memoria => l.gameMemoriaTagline,
    GameKind.serpiente => l.gameSerpienteTagline,
  };

  String help(AppLocalizations l) => switch (this) {
    GameKind.sedes => l.gameSedesHelp,
    GameKind.crucigrama => l.gameCrucigramaHelp,
    GameKind.sudoku => l.gameSudokuHelp,
    GameKind.mercado => l.gameMercadoHelp,
    GameKind.memoria => l.gameMemoriaHelp,
    GameKind.serpiente => l.gameSerpienteHelp,
  };

  IconData get icon => switch (this) {
    GameKind.sedes => Icons.apartment_rounded,
    GameKind.crucigrama => Icons.grid_on_rounded,
    GameKind.sudoku => Icons.pin_rounded,
    GameKind.mercado => Icons.travel_explore_rounded,
    GameKind.memoria => Icons.style_rounded,
    GameKind.serpiente => Icons.route_rounded,
  };

  Color get color => switch (this) {
    GameKind.sedes => const Color(0xFFC50516),
    GameKind.crucigrama => const Color(0xFF8A4B14),
    GameKind.sudoku => const Color(0xFF3D4A5C),
    GameKind.mercado => const Color(0xFF0F6B5C),
    GameKind.memoria => const Color(0xFF7A2E8C),
    GameKind.serpiente => const Color(0xFF2E6B1F),
  };
}

/// Paleta de regiones de Sedes: suave para que la oficina (roja) destaque, y distinta
/// en luminosidad además de en tono (no depende solo del color: ver también el patrón).
const sedesPalette = <Color>[
  Color(0xFFF9D9A8),
  Color(0xFFBFE3D0),
  Color(0xFFC9D7F2),
  Color(0xFFF3C4C4),
  Color(0xFFE2D1F0),
  Color(0xFFFFF0A6),
  Color(0xFFCFE8F3),
  Color(0xFFE6D6C3),
  Color(0xFFD7EBB5),
  Color(0xFFF6CFE4),
];
