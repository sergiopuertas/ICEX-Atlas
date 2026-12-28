import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show AsyncNotifierProviderFamily;
import 'package:icex_atlas/core/api/page.dart';
import 'package:icex_atlas/core/api/paged_notifier.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/features/map/domain/map_models.dart';

/// Clubs: los míos primero. La búsqueda la hace el servidor (aquí solo están los cargados).
class ClubsList extends PagedNotifier<Club> {
  String _query = '';

  bool get searching => _query.isNotEmpty;

  @override
  Future<CursorPage<Club>> fetch(String? cursor) =>
      ref.read(clubsRepositoryProvider).list(query: _query, cursor: cursor);

  @override
  Object idOf(Club item) => item.id;

  /// Mantiene visible la lista anterior mientras llega la nueva.
  Future<void> search(String query) async {
    final q = query.trim();
    if (q == _query) return;
    _query = q;
    final next = await AsyncValue.guard(() => fetch(null));
    if (ref.mounted && _query == q) state = next;
  }
}

final AsyncNotifierProvider<ClubsList, CursorPage<Club>> clubsListProvider =
    AsyncNotifierProvider.autoDispose(ClubsList.new);

class ClubRequests extends PagedNotifier<ClubRequest> {
  ClubRequests(this.clubId);

  final String clubId;

  @override
  Future<CursorPage<ClubRequest>> fetch(String? cursor) =>
      ref.read(clubsRepositoryProvider).requests(clubId, cursor: cursor);

  @override
  Object idOf(ClubRequest item) => item.user.userId;

  /// Acepta o rechaza y la quita de la lista, sin recargar lo ya cargado.
  Future<void> resolve(String userId, {required bool accept}) async {
    await ref.read(clubsRepositoryProvider).resolve(clubId, userId, accept: accept);
    if (ref.mounted) updateItems((items) => items.where((r) => r.user.userId != userId).toList());
  }
}

final AsyncNotifierProviderFamily<ClubRequests, CursorPage<ClubRequest>, String>
clubRequestsProvider = AsyncNotifierProvider.autoDispose.family(ClubRequests.new);

class ClubMembers extends PagedNotifier<ClubMember> {
  ClubMembers(this.clubId);

  final String clubId;

  @override
  Future<CursorPage<ClubMember>> fetch(String? cursor) =>
      ref.read(clubsRepositoryProvider).members(clubId, cursor: cursor);

  @override
  Object idOf(ClubMember item) => item.user.userId;

  Future<void> setRole(String userId, {required bool admin}) async {
    await ref.read(clubsRepositoryProvider).setRole(clubId, userId, admin: admin);
    if (!ref.mounted) return;
    updateItems(
      (items) => [
        for (final m in items)
          if (m.user.userId == userId) ClubMember(user: m.user, isAdmin: admin) else m,
      ],
    );
  }
}

final AsyncNotifierProviderFamily<ClubMembers, CursorPage<ClubMember>, String> clubMembersProvider =
    AsyncNotifierProvider.autoDispose.family(ClubMembers.new);
