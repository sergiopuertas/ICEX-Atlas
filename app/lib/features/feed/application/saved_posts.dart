import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icex_atlas/core/api/page.dart';
import 'package:icex_atlas/core/api/paged_notifier.dart';
import 'package:icex_atlas/core/auth/session_controller.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/features/feed/domain/post.dart';

/// «Guardados»: publicaciones que el socio ha guardado para después (privado).
class SavedPosts extends PagedNotifier<Post> {
  @override
  Future<CursorPage<Post>> build() {
    ref.watch(sessionUserIdProvider);
    return super.build();
  }

  @override
  Future<CursorPage<Post>> fetch(String? cursor) =>
      ref.read(feedRepositoryProvider).saved(cursor: cursor);

  @override
  Object idOf(Post item) => item.id;
}

final savedPostsProvider = AsyncNotifierProvider<SavedPosts, CursorPage<Post>>(SavedPosts.new);
