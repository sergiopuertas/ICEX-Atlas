/// Menciones a socios y clubs dentro del texto de una publicación.
///
/// En el servidor el texto lleva el marcado `@[Nombre](u:<user_id>)` o `@[Club](c:<club_id>)`
/// (ver la migración de menciones). Al escribir, el compositor enseña solo `@Nombre` y guarda
/// aparte a quién se refiere; al publicar se convierte en marcado ([MentionDraft.encode]).
library;

enum MentionKind {
  socio('u'),
  club('c');

  const MentionKind(this.code);

  final String code;

  static MentionKind? parse(String code) => switch (code) {
    'u' => socio,
    'c' => club,
    _ => null,
  };
}

/// Una mención ya resuelta: a quién o a qué club apunta y con qué nombre se escribió.
class Mention {
  const Mention({required this.kind, required this.id, required this.nombre});

  final MentionKind kind;
  final String id;
  final String nombre;

  /// Marcado que entiende el servidor.
  String get markup => '@[${_clean(nombre)}](${kind.code}:$id)';

  /// Lo que se ve en el compositor y al leer.
  String get display => '@$nombre';

  bool sameAs(Mention o) => o.kind == kind && o.id == id && o.nombre == nombre;

  /// El nombre no puede llevar corchetes (romperían el marcado) y tiene un máximo.
  static String _clean(String s) {
    final c = s.replaceAll(RegExp(r'[\[\]]'), '').trim();
    return c.length > 120 ? c.substring(0, 120) : c;
  }
}

/// Trozo de un texto: texto normal o una mención.
sealed class TextPiece {
  const TextPiece();
}

final class PlainPiece extends TextPiece {
  const PlainPiece(this.text);

  final String text;
}

final class MentionPiece extends TextPiece {
  const MentionPiece(this.mention);

  final Mention mention;
}

final _markup = RegExp(
  r'@\[([^\]\[]{1,120})\]\((u|c):([0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12})\)',
);

/// Parte el texto del servidor en trozos (texto y menciones). Un marcado mal formado se
/// queda como texto.
List<TextPiece> parseMentions(String text) {
  final out = <TextPiece>[];
  var last = 0;
  for (final m in _markup.allMatches(text)) {
    if (m.start > last) out.add(PlainPiece(text.substring(last, m.start)));
    final kind = MentionKind.parse(m.group(2)!)!;
    out.add(MentionPiece(Mention(kind: kind, id: m.group(3)!, nombre: m.group(1)!)));
    last = m.end;
  }
  if (last < text.length) out.add(PlainPiece(text.substring(last)));
  return out;
}

/// Texto legible sin marcado (`@[Ana](u:…)` → `@Ana`): copiar, compartir, vistas previas.
String plainText(String text) => text.replaceAllMapped(_markup, (m) => '@${m.group(1)}');

/// Si el texto lleva alguna mención (evita trabajo con la mayoría de publicaciones).
bool hasMentions(String text) => text.contains('@[') && _markup.hasMatch(text);

/// Menciones elegidas mientras se escribe. El campo de texto muestra `@Nombre`; al publicar,
/// cada `@Nombre` que siga intacto en el texto se convierte en marcado.
class MentionDraft {
  final _mentions = <Mention>[];

  List<Mention> get mentions => List.unmodifiable(_mentions);

  void add(Mention m) {
    if (!_mentions.any(m.sameAs)) _mentions.add(m);
  }

  /// Quita las que ya no aparecen en [text] (la persona borró el nombre).
  void prune(String text) => _mentions.removeWhere((m) => !text.contains(m.display));

  void clear() => _mentions.clear();

  /// Texto con marcado para el servidor. Nombres más largos primero, para que «@Ana Ortega»
  /// no se quede en «@Ana» si también se mencionó a una «Ana». Solo se convierte cuando el
  /// nombre no va pegado a más letras (`@Anabel` no es `@Ana`).
  String encode(String text) {
    if (_mentions.isEmpty) return text;
    final sorted = [..._mentions]..sort((a, b) => b.display.length.compareTo(a.display.length));
    final pattern = RegExp(
      sorted.map((m) => RegExp.escape(m.display)).join('|') + r'(?![\p{L}\p{N}_])',
      unicode: true,
    );
    return text.replaceAllMapped(pattern, (match) {
      final hit = sorted.firstWhere((m) => m.display == match.group(0));
      return hit.markup;
    });
  }
}

/// Consulta de mención activa en el cursor: el texto tras la última `@` (sin saltos de
/// línea, máx. 40 caracteres y empezando a principio de palabra). `null` si no hay.
({int start, String query})? activeMentionQuery(String text, int cursor) {
  if (cursor < 0 || cursor > text.length) return null;
  final before = text.substring(0, cursor);
  final at = before.lastIndexOf('@');
  if (at < 0) return null;
  if (at > 0 && RegExp(r'[\p{L}\p{N}_]', unicode: true).hasMatch(before[at - 1])) return null;
  final query = before.substring(at + 1);
  if (query.length > 40 || query.contains('\n') || query.startsWith(' ')) return null;
  // Dos espacios seguidos: ya no se está escribiendo un nombre.
  if (query.contains('  ')) return null;
  return (start: at, query: query);
}
