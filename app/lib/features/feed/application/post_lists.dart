import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show AsyncNotifierProviderFamily;
import 'package:icex_atlas/core/api/page.dart';
import 'package:icex_atlas/core/api/paged_notifier.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/features/feed/application/post_interactions.dart';
import 'package:icex_atlas/features/feed/domain/post.dart';
import 'package:icex_atlas/features/profiles/domain/profile.dart';

/// Publicaciones de un perfil, de la más reciente a la más antigua.
class UserPosts extends PagedNotifier<Post> {
  UserPosts(this.userId);

  final String userId;

  @override
  Future<CursorPage<Post>> fetch(String? cursor) =>
      ref.read(feedRepositoryProvider).userPosts(userId, cursor: cursor);

  @override
  Object idOf(Post item) => item.id;
}

final AsyncNotifierProviderFamily<UserPosts, CursorPage<Post>, String> userPostsProvider =
    AsyncNotifierProvider.autoDispose.family(UserPosts.new);

/// Quién se ha apuntado a un evento u oferta (solo para quien publica).
class PostSignups extends PagedNotifier<ProfileCard> {
  PostSignups(this.postId);

  final String postId;

  @override
  Future<CursorPage<ProfileCard>> fetch(String? cursor) =>
      ref.read(feedRepositoryProvider).signups(postId, cursor: cursor);

  @override
  Object idOf(ProfileCard item) => item.userId;
}

final AsyncNotifierProviderFamily<PostSignups, CursorPage<ProfileCard>, String>
postSignupsProvider = AsyncNotifierProvider.autoDispose.family(PostSignups.new);

/// Comentarios de una publicación, del más antiguo al más reciente.
class CommentsController extends PagedNotifier<Comment> {
  CommentsController(this.postId);

  final String postId;

  @override
  Future<CursorPage<Comment>> fetch(String? cursor) =>
      ref.read(feedRepositoryProvider).comments(postId, cursor: cursor);

  @override
  Object idOf(Comment item) => item.id;

  /// Un comentario propio recién publicado ya está al final, aunque falten páginas por cargar:
  /// se reordena para que lo anterior quede antes.
  @override
  CursorPage<Comment> merge(CursorPage<Comment> loaded, CursorPage<Comment> next) {
    final all = super.merge(loaded, next);
    return all.withItems(
      [...all.items]..sort((a, b) {
        final byDate = a.createdAt.compareTo(b.createdAt);
        return byDate != 0 ? byDate : a.id.compareTo(b.id);
      }),
    );
  }

  /// [id] se reutiliza en reintentos (idempotente: un reintento no duplica el comentario).
  Future<void> add(String texto, {required String id, Post? post}) async {
    final c = await ref
        .read(feedRepositoryProvider)
        .addComment(id: id, postId: postId, texto: texto);
    if (!ref.mounted) return;
    updateItems((items) => [...items.where((x) => x.id != c.id), c]);
    // Contador +1 sobre la versión actual (antes se ponía el nº de comentarios cargados,
    // que con paginación no es el total).
    if (post != null) ref.read(postOverridesProvider.notifier).commentAdded(post);
  }

  /// Borra un comentario propio. Desaparece al momento; si falla, vuelve a su sitio.
  Future<void> remove(Comment c, {Post? post}) async {
    updateItems((items) => items.where((x) => x.id != c.id).toList());
    try {
      await ref.read(feedRepositoryProvider).deleteComment(c.id);
      if (ref.mounted && post != null) {
        ref.read(postOverridesProvider.notifier).commentRemoved(post);
      }
    } on Object {
      final now = ref.mounted ? state.value : null;
      if (now != null) {
        state = AsyncData(merge(now, CursorPage(items: [c], nextCursor: now.nextCursor)));
      }
      rethrow;
    }
  }
}

final AsyncNotifierProviderFamily<CommentsController, CursorPage<Comment>, String>
commentsControllerProvider = AsyncNotifierProvider.autoDispose.family(CommentsController.new);
