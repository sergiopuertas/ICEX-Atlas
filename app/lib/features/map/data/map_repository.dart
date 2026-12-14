import 'package:icex_atlas/core/api/api_client.dart';
import 'package:icex_atlas/features/map/domain/map_models.dart';
import 'package:icex_atlas/features/profiles/domain/profile.dart';

class Bounds {
  const Bounds({required this.west, required this.south, required this.east, required this.north});

  final double west;
  final double south;
  final double east;
  final double north;
}

class MapRepository {
  const MapRepository(this._api);

  final ApiClient _api;

  Future<MapViewData> clusters({
    required int zoom,
    required Bounds bounds,
    Set<Fase>? fases,
    bool includeClubs = true,
    bool soloRed = false,
  }) async => MapViewData.fromJson(
    await _api.rpcJson('map_clusters', {
      'p_zoom': zoom,
      'p_west': bounds.west,
      'p_south': bounds.south,
      'p_east': bounds.east,
      'p_north': bounds.north,
      'p_fases': fases == null || fases.length == Fase.values.length
          ? null
          : fases.map((f) => f.code).toList(),
      'p_include_clubs': includeClubs,
      'p_red': soloRed,
    }),
  );

  Future<List<ProfileCard>> alumniNear(double lat, double lng, {double radiusKm = 25}) async =>
      (await _api.rpcList('alumni_near', {
        'p_lat': lat,
        'p_lng': lng,
        'p_radius_km': radiusKm,
      })).map(ProfileCard.fromJson).toList();
}

class ClubsRepository {
  const ClubsRepository(this._api);

  final ApiClient _api;

  Future<List<Club>> list({String? query}) async =>
      (await _api.rpcList('list_clubs', {'p_query': query})).map(Club.fromJson).toList();

  Future<Club> get(String id) async =>
      Club.fromJson(await _api.rpcJson('get_club', {'p_club': id}));

  /// Unirse; si el club pide aprobación, queda una solicitud (con [mensaje] opcional).
  Future<Club> join(String id, {String? mensaje}) async =>
      Club.fromJson(await _api.rpcJson('join_club', {'p_club': id, 'p_mensaje': mensaje}));

  Future<Club> cancelRequest(String id) async =>
      Club.fromJson(await _api.rpcJson('cancel_club_request', {'p_club': id}));

  /// Crea el club; quien lo crea queda como admin. Idempotente por [id].
  Future<Club> create(String id, NewClub c) async => Club.fromJson(
    await _api.rpcJson('create_club', {
      'p_id': id,
      'p_nombre': c.nombre,
      'p_ciudad': c.ciudad,
      'p_pais': c.pais,
      'p_lat': c.lat,
      'p_lng': c.lng,
      'p_descripcion': c.descripcion,
      'p_requiere_aprobacion': c.requiereAprobacion,
    }),
  );

  Future<Club> update(
    String id, {
    String? nombre,
    String? descripcion,
    bool? requiereAprobacion,
  }) async => Club.fromJson(
    await _api.rpcJson('update_club', {
      'p_club': id,
      'p_nombre': nombre,
      'p_descripcion': descripcion,
      'p_requiere_aprobacion': requiereAprobacion,
    }),
  );

  Future<List<ClubRequest>> requests(String id) async =>
      (await _api.rpcList('list_club_requests', {'p_club': id})).map(ClubRequest.fromJson).toList();

  /// Acepta o rechaza; devuelve las solicitudes que quedan.
  Future<List<ClubRequest>> resolve(String id, String userId, {required bool accept}) async =>
      (await _api.rpcList('resolve_club_request', {
        'p_club': id,
        'p_user': userId,
        'p_aceptar': accept,
      })).map(ClubRequest.fromJson).toList();

  Future<List<ClubMember>> members(String id) async =>
      (await _api.rpcList('list_club_members', {'p_club': id})).map(ClubMember.fromJson).toList();

  Future<List<ClubMember>> setRole(String id, String userId, {required bool admin}) async =>
      (await _api.rpcList('set_club_member_role', {
        'p_club': id,
        'p_user': userId,
        'p_rol': admin ? 'organizador' : 'miembro',
      })).map(ClubMember.fromJson).toList();

  Future<Club> leave(String id) async =>
      Club.fromJson(await _api.rpcJson('leave_club', {'p_club': id}));

  Future<List<ClubEvent>> events({String? clubId}) async =>
      (await _api.rpcList('list_events', {'p_club': clubId})).map(ClubEvent.fromJson).toList();

  Future<ClubEvent> register(String eventId) async =>
      ClubEvent.fromJson(await _api.rpcJson('register_event', {'p_event': eventId}));

  Future<ClubEvent> cancel(String eventId) async =>
      ClubEvent.fromJson(await _api.rpcJson('cancel_event_registration', {'p_event': eventId}));
}
