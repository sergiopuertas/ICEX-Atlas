import 'dart:typed_data';

import 'package:icex_atlas/core/api/api_client.dart';
import 'package:icex_atlas/core/api/page.dart';
import 'package:icex_atlas/features/feed/domain/post.dart';
import 'package:icex_atlas/features/orientador/domain/post_search.dart';
import 'package:icex_atlas/features/profiles/domain/profile.dart';

/// Club ofrecido al mencionar.
class MentionClub {
  const MentionClub({required this.id, required this.nombre, this.ciudad, this.miembros = 0});

  factory MentionClub.fromJson(Map<String, dynamic> j) => MentionClub(
    id: j['id'] as String,
    nombre: j['nombre'] as String,
    ciudad: j['ciudad'] as String?,
    miembros: (j['miembros_count'] as num?)?.toInt() ?? 0,
  );

  final String id;
  final String nombre;
  final String? ciudad;
  final int miembros;
}

typedef MentionSuggestions = ({List<ProfileCard> socios, List<MentionClub> clubs});

class FeedRepository {
  const FeedRepository(this._api);

  final ApiClient _api;

  /// [FeedScope.siguiendo]: tú, a quien sigues, tus clubes y las novedades.
  /// [FeedScope.general]: toda la comunidad.
  Future<FeedPage> feed({
    String? cursor,
    int limit = 20,
    FeedScope scope = FeedScope.siguiendo,
  }) async => FeedPage.fromJson(
    await _api.rpcJson(
      switch (scope) {
        FeedScope.siguiendo => 'get_feed',
        FeedScope.general => 'get_feed_general',
      },
      {'p_cursor': cursor, 'p_limit': limit},
    ),
  );

  /// Lo más interesante de los últimos días de gente a la que aún no sigues (arranque en frío).
  Future<List<Post>> highlights({int limit = 10}) async =>
      (await _api.rpcList('community_highlights', {'p_limit': limit})).map(Post.fromJson).toList();

  Future<FeedPage> news({String? cursor}) async =>
      FeedPage.fromJson(await _api.rpcJson('get_news', {'p_cursor': cursor}));

  Future<CursorPage<Post>> userPosts(String userId, {String? cursor}) async => CursorPage.fromJson(
    await _api.rpcJson('get_user_posts', {'p_user': userId, 'p_cursor': cursor}),
    Post.fromJson,
  );

  Future<Post> post(String id) async => Post.fromJson(await _api.rpcJson('get_post', {'p_id': id}));

  /// Idempotente: el id (UUIDv7) lo genera la app, así un reintento no duplica.
  Future<Post> create({
    required String id,
    required String texto,
    PostTipo tipo = PostTipo.general,
    List<String> media = const [],
    String? clubId,
    String? compartidoDe,
    ActivityDetails? activity,
  }) async => Post.fromJson(
    await _api.rpcJson('create_post', {
      'p_id': id,
      'p_texto': texto,
      'p_tipo': tipo.code,
      'p_media': media,
      'p_club_id': clubId,
      'p_compartido_de': compartidoDe,
      if (activity != null) ...{
        'p_titulo': activity.titulo,
        'p_fecha_inicio': activity.fechaInicio?.toUtc().toIso8601String(),
        'p_lugar': activity.lugar,
        'p_plazas': activity.plazas,
        'p_inscripcion': activity.inscripcion,
      },
    }),
  );

  /// Novedad de la asociación (solo la cuenta de la asociación, rol admin): sale en el feed
  /// de todo el mundo y en Novedades.
  Future<Post> publishNews({
    required String id,
    required String titulo,
    required String texto,
    List<String> media = const [],
  }) async => Post.fromJson(
    await _api.rpcJson('admin_publish_news', {
      'p_id': id,
      'p_titulo': titulo,
      'p_texto': texto,
      'p_media': media,
    }),
  );

  /// «Me apunto» a un evento u oferta (idempotente).
  Future<Post> signup(String postId) async =>
      Post.fromJson(await _api.rpcJson('signup_post', {'p_post': postId}));

  Future<Post> cancelSignup(String postId) async =>
      Post.fromJson(await _api.rpcJson('cancel_post_signup', {'p_post': postId}));

  /// Quién se ha apuntado (solo para quien publica).
  Future<CursorPage<ProfileCard>> signups(String postId, {String? cursor}) async =>
      CursorPage.fromJson(
        await _api.rpcJson('get_post_signups_page', {'p_post': postId, 'p_cursor': cursor}),
        ProfileCard.fromJson,
      );

  /// Fotos del «después» de un evento (sustituye la lista).
  Future<Post> setAfterMedia(String postId, List<String> media) async => Post.fromJson(
    await _api.rpcJson('set_post_after_media', {'p_post': postId, 'p_media': media}),
  );

  Future<void> delete(String id) => _api.rpc('delete_post', {'p_id': id});

  /// Guardar / quitar de «Guardados» (idempotente). Devuelve el estado final.
  Future<bool> setSaved(String postId, {required bool value}) async {
    final r = await _api.rpcJson(value ? 'save_post' : 'unsave_post', {'p_post': postId});
    return r['guardado'] as bool? ?? value;
  }

  /// «Guardados», del último guardado al primero.
  Future<CursorPage<Post>> saved({String? cursor}) async => CursorPage.fromJson(
    await _api.rpcJson('get_saved_posts', {'p_cursor': cursor}),
    Post.fromJson,
  );

  /// Orientador: publicaciones que encajan con la búsqueda, las que más coinciden primero.
  Future<PostSearchResults> search(PostSearch search, {String? cursor}) async =>
      PostSearchResults.fromJson(
        await _api.rpcJson('search_posts', {...search.toParams(), 'p_cursor': cursor}),
      );

  /// Socios y clubs que encajan con lo escrito tras «@» (tu red primero).
  Future<MentionSuggestions> mentionSuggestions(String query) async {
    final r = await _api.rpcJson('mention_suggestions', {'p_query': query, 'p_limit': 6});
    return (
      socios: (r['socios'] as List? ?? const [])
          .map((e) => ProfileCard.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      clubs: (r['clubs'] as List? ?? const [])
          .map((e) => MentionClub.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }

  Future<String> uploadImage(Uint8List bytes) => _api.uploadImage(bytes, bucket: 'post-media');

  Future<({bool recomendado, int count})> setRecommended(
    String postId, {
    required bool value,
  }) async {
    final r = await _api.rpcJson(value ? 'recommend' : 'unrecommend', {'p_post': postId});
    return (
      recomendado: r['recomendado'] as bool,
      count: (r['recomendaciones_count'] as num?)?.toInt() ?? 0,
    );
  }

  Future<CursorPage<Comment>> comments(String postId, {String? cursor}) async =>
      CursorPage.fromJson(
        await _api.rpcJson('get_comments', {'p_post': postId, 'p_cursor': cursor}),
        Comment.fromJson,
      );

  Future<Comment> addComment({
    required String id,
    required String postId,
    required String texto,
  }) async => Comment.fromJson(
    await _api.rpcJson('add_comment', {'p_id': id, 'p_post': postId, 'p_texto': texto}),
  );

  Future<void> deleteComment(String id) => _api.rpc('delete_comment', {'p_id': id});
}
