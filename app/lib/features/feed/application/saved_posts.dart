import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icex_atlas/core/api/page.dart';
import 'package:icex_atlas/core/auth/session_controller.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/features/feed/domain/post.dart';

/// «Guardados»: publicaciones que el socio ha guardado para después (privado).
class SavedPosts extends AsyncNotifier<CursorPage<Post>> {
  bool _loading = false;

  @override
  Future<CursorPage<Post>> build() {
    ref.watch(sessionUserIdProvider);
    return ref.watch(feedRepositoryProvider).saved();
  }

  Future<void> loadMore() async {
    final s = state.value;
    if (s == null || !s.hasMore || _loading) return;
    _loading = true;
    try {
      final next = await ref.read(feedRepositoryProvider).saved(cursor: s.nextCursor);
      if (ref.mounted) state = AsyncData(s.append(next));
    } on Object {
      // Sin red: se reintentará al volver a llegar al final.
    } finally {
      _loading = false;
    }
  }
}

final savedPostsProvider = AsyncNotifierProvider<SavedPosts, CursorPage<Post>>(SavedPosts.new);
