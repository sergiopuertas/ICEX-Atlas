/// Página de una lista paginada por cursor (keyset). `nextCursor == null` → no hay más.
class CursorPage<T> {
  const CursorPage({required this.items, this.nextCursor, this.total});

  factory CursorPage.fromJson(Map<String, dynamic> json, T Function(Map<String, dynamic>) parse) =>
      CursorPage(
        items: (json['items'] as List? ?? const [])
            .map((e) => parse(Map<String, dynamic>.from(e as Map)))
            .toList(),
        nextCursor: json['next_cursor'] as String?,
        total: (json['total'] as num?)?.toInt(),
      );

  final List<T> items;
  final String? nextCursor;
  final int? total;

  bool get hasMore => nextCursor != null;

  /// Añade la página siguiente. Si mientras tanto cambió el orden en el servidor, un elemento
  /// puede venir repetido: [idOf] evita que salga dos veces.
  CursorPage<T> append(CursorPage<T> next, {required Object Function(T) idOf}) {
    final known = items.map(idOf).toSet();
    return CursorPage(
      items: [...items, ...next.items.where((x) => !known.contains(idOf(x)))],
      nextCursor: next.nextCursor,
      total: next.total ?? total,
    );
  }

  CursorPage<T> withItems(List<T> items) =>
      CursorPage(items: items, nextCursor: nextCursor, total: total);
}
