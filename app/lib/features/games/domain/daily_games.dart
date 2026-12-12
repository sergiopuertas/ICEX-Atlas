import 'package:icex_atlas/features/games/domain/engines/common.dart';
import 'package:icex_atlas/features/profiles/domain/profile.dart';

/// Los pasatiempos. El orden es el de la pantalla (y el que devuelve el servidor).
enum GameKind {
  sedes('sedes'),
  crucigrama('crucigrama'),
  sudoku('sudoku'),
  mercado('mercado'),
  memoria('memoria'),
  serpiente('serpiente');

  const GameKind(this.code);

  final String code;

  static GameKind? parse(String? s) {
    for (final k in values) {
      if (k.code == s) return k;
    }
    return null;
  }

  /// Memoria y Serpiente se pueden repetir (cuenta la mejor partida).
  bool get replayable => this == memoria || this == serpiente;

  /// Juegos con reloj en pantalla (en Serpiente cuenta la puntuación, no el tiempo).
  bool get timed => this != serpiente;
}

class GameResult {
  const GameResult({
    required this.completado,
    required this.tiempoMs,
    required this.puntuacion,
    this.movimientos,
    this.pistas,
    this.puntos,
    this.partidas = 1,
    this.pending = false,
  });

  factory GameResult.fromJson(Map<String, dynamic> j) => GameResult(
    completado: j['completado'] as bool? ?? false,
    tiempoMs: (j['tiempo_ms'] as num?)?.toInt() ?? 0,
    puntuacion: (j['puntuacion'] as num?)?.toInt() ?? 0,
    movimientos: (j['movimientos'] as num?)?.toInt(),
    pistas: (j['pistas'] as num?)?.toInt(),
    puntos: (j['puntos'] as num?)?.toInt(),
    partidas: (j['partidas'] as num?)?.toInt() ?? 1,
    pending: j['pending'] as bool? ?? false,
  );

  final bool completado;
  final int tiempoMs;
  final int puntuacion;
  final int? movimientos;
  final int? pistas;
  final int? puntos;
  final int partidas;

  /// Terminado sin conexión: aún no lo ha confirmado el servidor.
  final bool pending;

  Duration get tiempo => Duration(milliseconds: tiempoMs);

  Map<String, dynamic> toJson() => {
    'completado': completado,
    'tiempo_ms': tiempoMs,
    'puntuacion': puntuacion,
    'movimientos': movimientos,
    'pistas': pistas,
    'puntos': puntos,
    'partidas': partidas,
    'pending': pending,
  };
}

class ChallengeFrom {
  const ChallengeFrom({required this.id, required this.from});

  factory ChallengeFrom.fromJson(Map<String, dynamic> j) => ChallengeFrom(
    id: j['id'] as String,
    from: ProfileCard.fromJson(Map<String, dynamic>.from(j['de'] as Map)),
  );

  final String id;
  final ProfileCard from;
}

/// El pasatiempo de un juego para hoy.
class DailyGame {
  const DailyGame({
    required this.id,
    required this.kind,
    required this.fecha,
    required this.numero,
    required this.contenido,
    this.tematica = false,
    this.dificultad = 1,
    this.myResult,
    this.solucion,
    this.followedPlayed = 0,
    this.followedSample = const [],
    this.challenges = const [],
  });

  factory DailyGame.fromJson(Map<String, dynamic> j) => DailyGame(
    id: j['id'] as String,
    kind: GameKind.parse(j['juego'] as String?) ?? GameKind.sudoku,
    fecha: j['fecha'] as String,
    numero: (j['numero'] as num?)?.toInt() ?? 0,
    tematica: j['tematica'] as bool? ?? false,
    dificultad: (j['dificultad'] as num?)?.toInt() ?? 1,
    contenido: Map<String, dynamic>.from(j['contenido'] as Map),
    myResult: j['mi_resultado'] is Map
        ? GameResult.fromJson(Map<String, dynamic>.from(j['mi_resultado'] as Map))
        : null,
    solucion: j['solucion'] is Map ? Map<String, dynamic>.from(j['solucion'] as Map) : null,
    followedPlayed: (j['seguidos_jugado'] as num?)?.toInt() ?? 0,
    followedSample: [
      for (final p in j['seguidos_muestra'] as List? ?? const [])
        ProfileCard.fromJson(Map<String, dynamic>.from(p as Map)),
    ],
    challenges: [
      for (final c in j['retos'] as List? ?? const [])
        ChallengeFrom.fromJson(Map<String, dynamic>.from(c as Map)),
    ],
  );

  final String id;
  final GameKind kind;
  final String fecha;
  final int numero;
  final bool tematica;
  final int dificultad;
  final Map<String, dynamic> contenido;
  final GameResult? myResult;

  /// Solo tras terminar (crucigrama y ¿Qué mercado es?).
  final Map<String, dynamic>? solucion;
  final int followedPlayed;
  final List<ProfileCard> followedSample;
  final List<ChallengeFrom> challenges;

  bool get played => myResult != null;

  /// Para el subtítulo: «7×7», «9×9»…
  int? get boardSize => (contenido['size'] as num?)?.toInt();

  DailyGame withResult(GameResult r, {Map<String, dynamic>? solucion}) => DailyGame(
    id: id,
    kind: kind,
    fecha: fecha,
    numero: numero,
    contenido: contenido,
    tematica: tematica,
    dificultad: dificultad,
    myResult: r,
    solucion: solucion ?? this.solucion,
    followedPlayed: followedPlayed,
    followedSample: followedSample,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'juego': kind.code,
    'fecha': fecha,
    'numero': numero,
    'tematica': tematica,
    'dificultad': dificultad,
    'contenido': contenido,
    'mi_resultado': myResult?.toJson(),
    'solucion': solucion,
    'seguidos_jugado': followedPlayed,
    'seguidos_muestra': [for (final p in followedSample) p.toJson()],
    'retos': const <Object>[],
  };
}

class Mission {
  const Mission({
    required this.code,
    required this.titulo,
    required this.descripcion,
    required this.objetivo,
    required this.progreso,
    required this.social,
    this.icono = 'flag',
    this.completada = false,
  });

  factory Mission.fromJson(Map<String, dynamic> j) => Mission(
    code: j['code'] as String,
    titulo: j['titulo'] as String? ?? '',
    descripcion: j['descripcion'] as String? ?? '',
    objetivo: (j['objetivo'] as num?)?.toInt() ?? 1,
    progreso: (j['progreso'] as num?)?.toInt() ?? 0,
    social: j['social'] as bool? ?? false,
    icono: j['icono'] as String? ?? 'flag',
    completada: j['completada'] as bool? ?? false,
  );

  final String code;
  final String titulo;
  final String descripcion;
  final int objetivo;
  final int progreso;
  final bool social;
  final String icono;
  final bool completada;

  double get ratio => objetivo == 0 ? 1 : (progreso / objetivo).clamp(0, 1);

  Map<String, dynamic> toJson() => {
    'code': code,
    'titulo': titulo,
    'descripcion': descripcion,
    'objetivo': objetivo,
    'progreso': progreso,
    'social': social,
    'icono': icono,
    'completada': completada,
  };
}

class GameSettings {
  const GameSettings({this.showInRanking = true, this.showMissions = true, this.showOnHome = true});

  factory GameSettings.fromJson(Map<String, dynamic> j) => GameSettings(
    showInRanking: j['mostrar_en_ranking'] as bool? ?? true,
    showMissions: j['mostrar_misiones'] as bool? ?? true,
    showOnHome: j['mostrar_en_inicio'] as bool? ?? true,
  );

  final bool showInRanking;
  final bool showMissions;
  final bool showOnHome;

  GameSettings copyWith({bool? showInRanking, bool? showMissions, bool? showOnHome}) =>
      GameSettings(
        showInRanking: showInRanking ?? this.showInRanking,
        showMissions: showMissions ?? this.showMissions,
        showOnHome: showOnHome ?? this.showOnHome,
      );

  Map<String, dynamic> toJson() => {
    'mostrar_en_ranking': showInRanking,
    'mostrar_misiones': showMissions,
    'mostrar_en_inicio': showOnHome,
  };
}

/// Lo que devuelve `games_today`: los pasatiempos del día, racha, ajustes y misiones.
class DailyGames {
  const DailyGames({
    required this.fecha,
    required this.games,
    this.racha = 0,
    this.rachaMax = 0,
    this.settings = const GameSettings(),
    this.missions = const [],
    this.offline = false,
  });

  factory DailyGames.fromJson(Map<String, dynamic> j, {bool offline = false}) => DailyGames(
    fecha: j['fecha'] as String,
    games: [
      // Un juego que esta versión no conoce (añadido después en el servidor) se omite.
      for (final g in j['juegos'] as List? ?? const [])
        if (GameKind.parse((g as Map)['juego'] as String?) != null)
          DailyGame.fromJson(Map<String, dynamic>.from(g)),
    ],
    racha: (j['racha'] as num?)?.toInt() ?? 0,
    rachaMax: (j['racha_max'] as num?)?.toInt() ?? 0,
    settings: GameSettings.fromJson(Map<String, dynamic>.from(j['ajustes'] as Map? ?? const {})),
    missions: [
      for (final m in j['misiones'] as List? ?? const [])
        Mission.fromJson(Map<String, dynamic>.from(m as Map)),
    ],
    offline: offline,
  );

  final String fecha;
  final List<DailyGame> games;
  final int racha;
  final int rachaMax;
  final GameSettings settings;
  final List<Mission> missions;

  /// Datos guardados en el dispositivo (no se ha podido contactar con el servidor).
  final bool offline;

  int get completed => games.where((g) => g.played).length;

  DailyGame? byKind(GameKind k) {
    for (final g in games) {
      if (g.kind == k) return g;
    }
    return null;
  }

  List<ChallengeFrom> get pendingChallenges => [for (final g in games) ...g.challenges];

  DailyGames copyWith({
    List<DailyGame>? games,
    int? racha,
    int? rachaMax,
    GameSettings? settings,
    List<Mission>? missions,
    bool? offline,
  }) => DailyGames(
    fecha: fecha,
    games: games ?? this.games,
    racha: racha ?? this.racha,
    rachaMax: rachaMax ?? this.rachaMax,
    settings: settings ?? this.settings,
    missions: missions ?? this.missions,
    offline: offline ?? this.offline,
  );

  DailyGames replace(DailyGame g) => copyWith(
    games: [
      for (final x in games)
        if (x.id == g.id) g else x,
    ],
  );

  Map<String, dynamic> toJson() => {
    'fecha': fecha,
    'juegos': [for (final g in games) g.toJson()],
    'racha': racha,
    'racha_max': rachaMax,
    'ajustes': settings.toJson(),
    'misiones': [for (final m in missions) m.toJson()],
  };
}

/// Resultado que se envía al terminar una partida.
class GameSubmission {
  const GameSubmission({
    required this.puzzleId,
    required this.kind,
    required this.answer,
    required this.elapsed,
    this.moves,
    this.hints,
    this.points,
    this.completed = true,
  });

  factory GameSubmission.fromJson(Map<String, dynamic> j) => GameSubmission(
    puzzleId: j['puzzle_id'] as String,
    kind: GameKind.parse(j['juego'] as String?) ?? GameKind.sudoku,
    answer: Map<String, dynamic>.from(j['respuesta'] as Map),
    elapsed: Duration(milliseconds: (j['tiempo_ms'] as num).toInt()),
    moves: (j['movimientos'] as num?)?.toInt(),
    hints: (j['pistas'] as num?)?.toInt(),
    points: (j['puntos'] as num?)?.toInt(),
    completed: j['completado'] as bool? ?? true,
  );

  final String puzzleId;
  final GameKind kind;
  final Map<String, dynamic> answer;
  final Duration elapsed;
  final int? moves;
  final int? hints;
  final int? points;
  final bool completed;

  Map<String, dynamic> toJson() => {
    'puzzle_id': puzzleId,
    'juego': kind.code,
    'respuesta': answer,
    'tiempo_ms': elapsed.inMilliseconds,
    'movimientos': moves,
    'pistas': hints,
    'puntos': points,
    'completado': completed,
  };
}

/// Respuesta del servidor al enviar un resultado.
class SubmitOutcome {
  const SubmitOutcome({
    required this.completado,
    required this.puntuacion,
    this.nuevo = true,
    this.racha = 0,
    this.rachaMax = 0,
    this.posicion,
    this.participantes,
    this.solucion,
    this.pending = false,
  });

  factory SubmitOutcome.fromJson(Map<String, dynamic> j) => SubmitOutcome(
    completado: j['completado'] as bool? ?? false,
    puntuacion: (j['puntuacion'] as num?)?.toInt() ?? 0,
    nuevo: j['nuevo'] as bool? ?? true,
    racha: (j['racha'] as num?)?.toInt() ?? 0,
    rachaMax: (j['racha_max'] as num?)?.toInt() ?? 0,
    posicion: (j['posicion'] as num?)?.toInt(),
    participantes: (j['participantes'] as num?)?.toInt(),
    solucion: j['solucion'] is Map ? Map<String, dynamic>.from(j['solucion'] as Map) : null,
  );

  final bool completado;
  final int puntuacion;
  final bool nuevo;
  final int racha;
  final int rachaMax;

  /// Puesto entre las personas que sigues (1 = primero).
  final int? posicion;
  final int? participantes;
  final Map<String, dynamic>? solucion;

  /// Sin conexión: guardado para enviarlo más tarde; la puntuación es la calculada aquí.
  final bool pending;
}

class LeaderboardEntry {
  const LeaderboardEntry({
    required this.posicion,
    required this.puntuacion,
    required this.perfil,
    this.tiempoMs = 0,
    this.juegos = 0,
    this.racha = 0,
    this.yo = false,
  });

  factory LeaderboardEntry.fromJson(Map<String, dynamic> j) => LeaderboardEntry(
    posicion: (j['posicion'] as num?)?.toInt() ?? 0,
    puntuacion: (j['puntuacion'] as num?)?.toInt() ?? 0,
    tiempoMs: (j['tiempo_ms'] as num?)?.toInt() ?? 0,
    juegos: (j['juegos'] as num?)?.toInt() ?? 0,
    racha: (j['racha'] as num?)?.toInt() ?? 0,
    yo: j['yo'] as bool? ?? false,
    perfil: ProfileCard.fromJson(Map<String, dynamic>.from(j['perfil'] as Map)),
  );

  final int posicion;
  final int puntuacion;
  final int tiempoMs;
  final int juegos;
  final int racha;
  final bool yo;
  final ProfileCard perfil;
}

enum LeaderboardPeriod { hoy, semana }

/// Puntuación como la calcula el servidor (`games.score`), para mostrarla al instante y
/// sin conexión. El servidor siempre recalcula la que cuenta.
int localScore(GameKind kind, Map<String, dynamic> contenido, GameSubmission s) {
  if (!s.completed && kind != GameKind.serpiente) return 0;
  final t = s.elapsed.inMilliseconds;
  int bonus(int msPerPoint) => (100 - t ~/ msPerPoint).clamp(0, 100);
  return switch (kind) {
    GameKind.sedes => 100 + bonus(3000),
    GameKind.sudoku => 100 + bonus((contenido['size'] as num?)?.toInt() == 6 ? 3000 : 9000),
    GameKind.crucigrama => 100 + bonus(4000),
    GameKind.mercado =>
      100 + 20 * ((contenido['pistas'] as List).length - (s.hints ?? 1)).clamp(0, 100),
    GameKind.memoria =>
      100 +
          (100 - 5 * ((s.moves ?? 0) - (contenido['pares'] as List).length).clamp(0, 1000)).clamp(
            0,
            100,
          ),
    GameKind.serpiente => (5 * (s.points ?? 0)).clamp(0, 200),
  };
}

/// Texto para compartir el resultado sin desvelar la solución.
String shareText({
  required String title,
  required int numero,
  required GameResult result,
  required GameKind kind,
  int racha = 0,
}) {
  final lines = <String>['ICEX Atlas · $title #$numero'];
  final detail = switch (kind) {
    GameKind.serpiente => '🐍 ${result.puntos ?? 0} piezas',
    GameKind.mercado =>
      result.completado
          ? '🌍 ${'🟥' * ((result.pistas ?? 1) - 1)}🟩 (${result.pistas ?? 1}/5)'
          : '🌍 🟥🟥🟥🟥🟥 (x/5)',
    GameKind.memoria =>
      '🧠 ${result.movimientos ?? 0} movimientos · ⏱ ${formatDuration(result.tiempo)}',
    _ => '⏱ ${formatDuration(result.tiempo)}',
  };
  lines.add(detail);
  if (racha > 1) lines.add('🔥 $racha días seguidos');
  lines.add('🟥🟨🟥 ${result.puntuacion} puntos');
  return lines.join('\n');
}
