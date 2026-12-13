import 'package:icex_atlas/features/profiles/domain/profile.dart';

/// Cluster calculado en SQL (PostGIS, rejilla por zoom). `alumni` solo si count == 1.
class MapCluster {
  const MapCluster({required this.lat, required this.lng, required this.count, this.alumni});

  factory MapCluster.fromJson(Map<String, dynamic> j) => MapCluster(
    lat: (j['lat'] as num).toDouble(),
    lng: (j['lng'] as num).toDouble(),
    count: (j['count'] as num).toInt(),
    alumni: j['alumni'] == null
        ? null
        : ProfileCard.fromJson(Map<String, dynamic>.from(j['alumni'] as Map)),
  );

  final double lat;
  final double lng;
  final int count;
  final ProfileCard? alumni;

  bool get isSingle => count == 1 && alumni != null;
}

class Club {
  const Club({
    required this.id,
    required this.nombre,
    required this.ciudad,
    required this.pais,
    required this.lat,
    required this.lng,
    this.miembrosCount = 0,
    this.descripcion,
    this.miRol,
    this.proximosEventos = const [],
    this.requiereAprobacion = false,
    this.solicitudPendiente = false,
    this.solicitudesCount,
    this.organizadores = const [],
  });

  factory Club.fromJson(Map<String, dynamic> j) => Club(
    id: j['id'] as String,
    nombre: j['nombre'] as String,
    ciudad: j['ciudad'] as String? ?? '',
    pais: j['pais'] as String? ?? '',
    lat: (j['lat'] as num?)?.toDouble() ?? 0,
    lng: (j['lng'] as num?)?.toDouble() ?? 0,
    miembrosCount: (j['miembros_count'] as num?)?.toInt() ?? 0,
    descripcion: j['descripcion'] as String?,
    miRol: j['mi_rol'] as String?,
    proximosEventos: (j['proximos_eventos'] as List? ?? const [])
        .map((e) => ClubEvent.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(),
    requiereAprobacion: j['requiere_aprobacion'] as bool? ?? false,
    solicitudPendiente: j['solicitud_pendiente'] as bool? ?? false,
    solicitudesCount: (j['solicitudes_count'] as num?)?.toInt(),
    organizadores: (j['organizadores'] as List? ?? const [])
        .map((e) => ProfileCard.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(),
  );

  final String id;
  final String nombre;
  final String ciudad;
  final String pais;
  final double lat;
  final double lng;
  final int miembrosCount;
  final String? descripcion;
  final String? miRol;
  final List<ClubEvent> proximosEventos;

  /// Unirse crea una solicitud que aprueba un admin del club.
  final bool requiereAprobacion;

  /// La persona que mira ya ha pedido entrar.
  final bool solicitudPendiente;

  /// Solicitudes por revisar (solo lo reciben los admins del club).
  final int? solicitudesCount;

  /// Admins del club (rol organizador).
  final List<ProfileCard> organizadores;

  bool get isMember => miRol != null;

  /// Admin del club: acepta solicitudes, nombra admins y edita el club.
  bool get isAdmin => miRol == 'organizador';
}

/// Solicitud de entrada a un club.
class ClubRequest {
  const ClubRequest({required this.user, required this.createdAt, this.mensaje});

  factory ClubRequest.fromJson(Map<String, dynamic> j) => ClubRequest(
    user: ProfileCard.fromJson(Map<String, dynamic>.from(j['user'] as Map)),
    mensaje: j['mensaje'] as String?,
    createdAt: DateTime.parse(j['created_at'] as String),
  );

  final ProfileCard user;
  final String? mensaje;
  final DateTime createdAt;
}

/// Miembro de un club con su rol.
class ClubMember {
  const ClubMember({required this.user, required this.isAdmin});

  factory ClubMember.fromJson(Map<String, dynamic> j) => ClubMember(
    user: ProfileCard.fromJson(Map<String, dynamic>.from(j['user'] as Map)),
    isAdmin: j['rol'] == 'organizador',
  );

  final ProfileCard user;
  final bool isAdmin;
}

/// Datos para crear un club.
typedef NewClub = ({
  String nombre,
  String ciudad,
  String pais,
  double lat,
  double lng,
  String? descripcion,
  bool requiereAprobacion,
});

enum Inscripcion { ninguna, inscrito, listaEspera }

class ClubEvent {
  const ClubEvent({
    required this.id,
    required this.clubId,
    required this.titulo,
    required this.inicio,
    this.fin,
    this.lugar,
    this.onlineUrl,
    this.aforo,
    this.inscritosCount = 0,
    this.descripcion,
    this.clubNombre,
    this.inscripcion = Inscripcion.ninguna,
  });

  factory ClubEvent.fromJson(Map<String, dynamic> j) => ClubEvent(
    id: j['id'] as String,
    clubId: j['club_id'] as String,
    titulo: j['titulo'] as String,
    inicio: DateTime.parse(j['inicio'] as String),
    fin: j['fin'] == null ? null : DateTime.parse(j['fin'] as String),
    lugar: j['lugar'] as String?,
    onlineUrl: j['online_url'] as String?,
    aforo: (j['aforo'] as num?)?.toInt(),
    inscritosCount: (j['inscritos_count'] as num?)?.toInt() ?? 0,
    descripcion: j['descripcion'] as String?,
    clubNombre: j['club_nombre'] as String?,
    inscripcion: switch (j['mi_inscripcion']) {
      'inscrito' => Inscripcion.inscrito,
      'lista_espera' => Inscripcion.listaEspera,
      _ => Inscripcion.ninguna,
    },
  );

  final String id;
  final String clubId;
  final String titulo;
  final DateTime inicio;
  final DateTime? fin;
  final String? lugar;
  final String? onlineUrl;
  final int? aforo;
  final int inscritosCount;
  final String? descripcion;
  final String? clubNombre;
  final Inscripcion inscripcion;

  bool get isFull => aforo != null && inscritosCount >= aforo!;
}

/// Tu propio punto en el mapa: va aparte de los grupos y se pinta con otro icono.
class MyMapPoint {
  const MyMapPoint({required this.lat, required this.lng, required this.card});

  factory MyMapPoint.fromJson(Map<String, dynamic> j) => MyMapPoint(
    lat: (j['lat'] as num).toDouble(),
    lng: (j['lng'] as num).toDouble(),
    card: ProfileCard.fromJson(j),
  );

  final double lat;
  final double lng;
  final ProfileCard card;
}

class MapViewData {
  const MapViewData({required this.clusters, required this.clubs, required this.total, this.me});

  factory MapViewData.fromJson(Map<String, dynamic> j) => MapViewData(
    clusters: (j['clusters'] as List? ?? const [])
        .map((e) => MapCluster.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(),
    clubs: (j['clubs'] as List? ?? const [])
        .map((e) => Club.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(),
    total: (j['total'] as num?)?.toInt() ?? 0,
    me: j['me'] == null ? null : MyMapPoint.fromJson(Map<String, dynamic>.from(j['me'] as Map)),
  );

  static const empty = MapViewData(clusters: [], clubs: [], total: 0);

  final List<MapCluster> clusters;
  final List<Club> clubs;

  /// Null si aún no tienes ciudad en el perfil (o no se reconoce).
  final MyMapPoint? me;
  final int total;
}
