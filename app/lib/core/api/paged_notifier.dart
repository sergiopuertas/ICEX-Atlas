import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icex_atlas/core/api/page.dart';

/// Pide páginas de una en una. Las listas avisan en cada píxel de scroll cerca del final: sin
/// esto se lanzaban varias peticiones iguales y, sin red, una ráfaga de reintentos.
class PageLoader {
  PageLoader({DateTime Function()? now}) : _now = now ?? DateTime.now;

  static const retryCooldown = Duration(seconds: 5);

  final DateTime Function() _now;
  bool _busy = false;
  DateTime? _failedAt;

  /// Ejecuta [load] salvo que ya haya una petición en curso o acabe de fallar otra. Un fallo no
  /// se propaga: la lista sigue como estaba y se reintenta al volver a acercarse al final.
  Future<void> run(Future<void> Function() load) async {
    final failed = _failedAt;
    if (_busy || (failed != null && _now().difference(failed) < retryCooldown)) return;
    _busy = true;
    try {
      await load();
      _failedAt = null;
    } on Object {
      _failedAt = _now();
    } finally {
      _busy = false;
    }
  }
}

/// Lista por lotes: la primera página al abrir y las siguientes con [loadMore].
abstract class PagedNotifier<T> extends AsyncNotifier<CursorPage<T>> {
  final _loader = PageLoader();

  /// Pide una página ([cursor] null = la primera).
  Future<CursorPage<T>> fetch(String? cursor);

  /// Identificador de un elemento, para no repetirlo entre páginas.
  Object idOf(T item);

  @override
  Future<CursorPage<T>> build() => fetch(null);

  Future<void> loadMore() => _loader.run(() async {
    final cursor = state.value?.nextCursor;
    if (cursor == null || state.isLoading) return;
    final next = await fetch(cursor);
    final now = ref.mounted ? state.value : null;
    // Si la lista se recargó mientras tanto, esta página ya no va a continuación.
    if (now == null || now.nextCursor != cursor) return;
    state = AsyncData(merge(now, next));
  });

  /// Une la página siguiente a lo cargado.
  CursorPage<T> merge(CursorPage<T> loaded, CursorPage<T> next) => loaded.append(next, idOf: idOf);

  /// Cambia lo ya cargado (quitar, añadir o sustituir) sin volver a pedirlo.
  void updateItems(List<T> Function(List<T> items) change) {
    final now = state.value;
    if (now != null) state = AsyncData(now.withItems(change(now.items)));
  }
}
