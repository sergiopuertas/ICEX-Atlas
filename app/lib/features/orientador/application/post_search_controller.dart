import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icex_atlas/core/auth/session_controller.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/features/orientador/domain/post_search.dart';

class PostSearchState {
  const PostSearchState({
    this.search = const PostSearch(),
    this.results,
    this.loading = false,
    this.notUnderstood = false,
    this.error,
  });

  final PostSearch search;
  final PostSearchResults? results;
  final bool loading;

  /// El último mensaje no traía nada que buscar («hola»).
  final bool notUnderstood;
  final Object? error;
}

/// Orientador sin IA: busca publicaciones y afina con cada mensaje o filtro. Lo escrito no se
/// guarda en ningún sitio; se conserva mientras dure la sesión y empieza de cero al cambiar de socio.
class PostSearchController extends Notifier<PostSearchState> {
  /// Cada búsqueda invalida a las anteriores: una respuesta lenta no pisa a la última.
  int _request = 0;
  bool _loadingMore = false;

  @override
  PostSearchState build() {
    ref.watch(sessionUserIdProvider);
    _request++;
    _loadingMore = false;
    return const PostSearchState();
  }

  Future<void> say(String message) async {
    final parsed = PostSearch.parse(message);
    if (parsed.isEmpty) {
      state = PostSearchState(
        search: state.search,
        results: state.results,
        loading: state.loading,
        notUnderstood: true,
      );
      return;
    }
    await apply(state.search.refine(parsed));
  }

  Future<void> apply(PostSearch search) async {
    final request = ++_request;
    _loadingMore = false;
    if (search.isEmpty) {
      state = const PostSearchState();
      return;
    }
    // Se mantienen los resultados anteriores mientras llegan los nuevos (sin parpadeos).
    state = PostSearchState(search: search, results: state.results, loading: true);
    try {
      final results = await ref.read(feedRepositoryProvider).search(search);
      if (!ref.mounted || request != _request) return;
      state = PostSearchState(search: search, results: results);
    } on Object catch (e) {
      if (ref.mounted && request == _request) state = PostSearchState(search: search, error: e);
    }
  }

  Future<void> retry() => apply(state.search);

  void restart() => apply(const PostSearch());

  Future<void> loadMore() async {
    final s = state;
    final results = s.results;
    if (results == null || !results.page.hasMore || s.loading || _loadingMore) return;
    _loadingMore = true;
    final request = _request;
    try {
      final next = await ref
          .read(feedRepositoryProvider)
          .search(s.search, cursor: results.page.nextCursor);
      if (!ref.mounted || request != _request) return;
      state = PostSearchState(search: s.search, results: results.append(next));
    } on Object {
      // Sin red: se reintentará al volver a llegar al final.
    } finally {
      if (request == _request) _loadingMore = false;
    }
  }
}

final postSearchControllerProvider = NotifierProvider<PostSearchController, PostSearchState>(
  PostSearchController.new,
);
