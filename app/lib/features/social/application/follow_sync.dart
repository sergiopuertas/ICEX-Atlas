import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icex_atlas/core/auth/session_controller.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/features/profiles/domain/profile.dart';
import 'package:icex_atlas/features/social/data/social_repository.dart';

/// Fuente única de «sigo / no sigo» durante la sesión.
///
/// Antes cada lista (sugerencias de Inicio, Red, perfil, seguidores) guardaba su propia copia:
/// si seguías a alguien desde la Red, en Inicio seguía saliendo «Seguir». Ahora todo seguir /
/// dejar de seguir pasa por aquí y las listas aplican [applyFollow] a sus tarjetas.
class FollowSync extends Notifier<Map<String, bool>> {
  final _inFlight = <String>{};

  @override
  Map<String, bool> build() {
    ref.watch(sessionUserIdProvider); // al cambiar de cuenta se empieza de cero
    return const {};
  }

  /// Sigue o deja de seguir (optimista; si falla, se deshace y se relanza el error).
  ///
  /// Mientras hay una petición en curso para esa persona se ignoran más toques: antes un
  /// doble toque lanzaba «seguir» y «dejar de seguir» a la vez y, si llegaban desordenadas,
  /// el botón y el servidor acababan distintos. Devuelve `null` si se ignoró.
  Future<FollowResult?> setFollowing(String userId, {required bool follow}) async {
    if (!_inFlight.add(userId)) return null;
    final before = state[userId];
    state = {...state, userId: follow};
    try {
      final social = ref.read(socialRepositoryProvider);
      final r = follow ? await social.follow(userId) : await social.unfollow(userId);
      if (ref.mounted) state = {...state, userId: r.isFollowing};
      return r;
    } on Object {
      if (ref.mounted) {
        state = {...state}..remove(userId);
        if (before != null) state = {...state, userId: before};
      }
      rethrow;
    } finally {
      _inFlight.remove(userId);
    }
  }
}

final followSyncProvider = NotifierProvider<FollowSync, Map<String, bool>>(FollowSync.new);

/// La tarjeta con el estado de seguimiento más reciente conocido. Ajusta también el número
/// de seguidores cuando el cambio es posterior a la carga de la tarjeta.
ProfileCard applyFollow(Map<String, bool> sync, ProfileCard p) {
  final f = sync[p.userId];
  if (f == null || f == p.isFollowing) return p;
  return p.copyWith(isFollowing: f, seguidoresCount: p.seguidoresCount + (f ? 1 : -1));
}
