import 'package:icex_atlas/core/api/page.dart';
import 'package:icex_atlas/core/utils/text_normalize.dart';
import 'package:icex_atlas/features/feed/domain/post.dart';
import 'package:icex_atlas/features/orientador/domain/orientador.dart';

/// Lo que busca el socio en el Orientador sin IA. Cada mensaje suma criterios: así se afina.
class PostSearch {
  const PostSearch({this.textos = const [], this.tipo, this.pais, this.sector, this.dias});

  /// Entiende frases sencillas («busco ofertas de energía en México de este mes») con reglas,
  /// sin IA: reconoce tipo, país, sector y fecha, y deja como texto lo que tenga significado.
  factory PostSearch.parse(String message) {
    // Palabras originales y normalizadas (sin tildes ni mayúsculas), en paralelo.
    final words = message
        .split(RegExp(r'[^\p{L}\p{N}+#&]+', unicode: true))
        .where((w) => w.isNotEmpty)
        .toList();
    final norm = [for (final w in words) normalizeText(w)];
    final used = List.filled(words.length, false);

    /// Busca la frase más larga de [phrases] y marca sus palabras como usadas.
    T? take<T>(Map<String, T> phrases) {
      final keys = phrases.keys.toList()..sort((a, b) => b.length.compareTo(a.length));
      for (final key in keys) {
        final parts = key.split(' ');
        for (var i = 0; i + parts.length <= norm.length; i++) {
          var match = true;
          for (var j = 0; j < parts.length && match; j++) {
            match = !used[i + j] && norm[i + j] == parts[j];
          }
          if (!match) continue;
          used.fillRange(i, i + parts.length, true);
          return phrases[key];
        }
      }
      return null;
    }

    final dias = take(_dates);
    final pais = take(_countries);
    final sector = take(_sectors);
    final tipo = take(_types);
    final rest = [
      for (var i = 0; i < words.length; i++)
        if (!used[i] && !_filler.contains(norm[i])) words[i],
    ];
    return PostSearch(
      textos: rest.isEmpty ? const [] : [rest.join(' ')],
      tipo: tipo,
      pais: pais,
      sector: sector,
      dias: dias,
    );
  }

  /// Palabras sueltas de cada mensaje; la publicación tiene que encajar con todos los textos.
  final List<String> textos;
  final PostTipo? tipo;
  final String? pais;
  final String? sector;

  /// Solo publicaciones de los últimos días.
  final int? dias;

  /// Límite de la API (`p_textos[1:8]`).
  static const maxTextos = 8;

  bool get isEmpty =>
      textos.isEmpty && tipo == null && pais == null && sector == null && dias == null;

  PostSearch copyWith({
    List<String>? textos,
    PostTipo? Function()? tipo,
    String? Function()? pais,
    String? Function()? sector,
    int? Function()? dias,
  }) => PostSearch(
    textos: textos ?? this.textos,
    tipo: tipo == null ? this.tipo : tipo(),
    pais: pais == null ? this.pais : pais(),
    sector: sector == null ? this.sector : sector(),
    dias: dias == null ? this.dias : dias(),
  );

  /// Suma lo que dice un mensaje nuevo: los filtros se sustituyen y las palabras se añaden.
  PostSearch refine(PostSearch other) {
    final all = [...textos, ...other.textos.where((t) => !textos.contains(t))];
    return PostSearch(
      textos: all.length > maxTextos ? all.sublist(all.length - maxTextos) : all,
      tipo: other.tipo ?? tipo,
      pais: other.pais ?? pais,
      sector: other.sector ?? sector,
      dias: other.dias ?? dias,
    );
  }

  Map<String, dynamic> toParams() => {
    'p_textos': textos,
    'p_tipo': tipo?.code,
    'p_pais': pais,
    'p_sector': sector,
    'p_dias': dias,
  };

  static const Map<String, int> _dates = {
    'hoy': 1,
    'esta semana': 7,
    'ultima semana': 7,
    'este mes': 30,
    'ultimo mes': 30,
    'reciente': 30,
    'recientes': 30,
    'este ano': 365,
    'ultimo ano': 365,
  };

  static const Map<String, PostTipo> _types = {
    'oferta': PostTipo.oportunidadLaboral,
    'ofertas': PostTipo.oportunidadLaboral,
    'empleo': PostTipo.oportunidadLaboral,
    'empleos': PostTipo.oportunidadLaboral,
    'trabajo': PostTipo.oportunidadLaboral,
    'trabajos': PostTipo.oportunidadLaboral,
    'vacante': PostTipo.oportunidadLaboral,
    'vacantes': PostTipo.oportunidadLaboral,
    'oportunidad laboral': PostTipo.oportunidadLaboral,
    'oportunidades laborales': PostTipo.oportunidadLaboral,
    'evento': PostTipo.evento,
    'eventos': PostTipo.evento,
    'encuentro': PostTipo.evento,
    'encuentros': PostTipo.evento,
    'logro': PostTipo.logro,
    'logros': PostTipo.logro,
    'comunicado': PostTipo.novedadOficial,
    'comunicados': PostTipo.novedadOficial,
  };

  static final Map<String, String> _countries = {
    for (final p in OrientadorCatalog.paises)
      normalizeText(p).replaceAll(RegExp('[^a-z0-9]+'), ' ').trim(): p,
    'eeuu': 'EE. UU.',
    'estados unidos': 'EE. UU.',
    'usa': 'EE. UU.',
    'emiratos arabes unidos': 'EAU',
    'emiratos arabes': 'EAU',
    'emiratos': 'EAU',
    'corea': 'Corea del Sur',
    'holanda': 'Países Bajos',
    'inglaterra': 'Reino Unido',
  };

  static final Map<String, String> _sectors = {
    for (final s in OrientadorCatalog.sectores) normalizeText(s): s,
    'agroalimentaria': 'Agroalimentario',
    'agroalimentacion': 'Agroalimentario',
    'tecnologico': 'Tecnología',
    'tecnologica': 'Tecnología',
  };

  /// Palabras de cortesía o de enlace: no ayudan a encontrar nada.
  static const Set<String> _filler = {
    'a',
    'al',
    'algo',
    'alguien',
    'alguna',
    'algun',
    'algunas',
    'algunos',
    'ahora',
    'aqui',
    'ayuda',
    'ayudas',
    'ayudame', 'buenas', 'buenos', 'busca', 'buscando', 'buscar', 'busco', 'como', 'con', 'cosas',
    'cual',
    'cuales',
    'dame',
    'de',
    'del',
    'desde',
    'dias',
    'donde',
    'e',
    'el',
    'ella',
    'en',
    'encontrar',
    'encuentra',
    'ensename',
    'es',
    'esta',
    'este',
    'estos',
    'favor',
    'gracias',
    'gustaria',
    'hay',
    'hola',
    'interesa',
    'la',
    'las',
    'lo',
    'los',
    'mas',
    'me',
    'mejor',
    'mi',
    'mis',
    'muestrame',
    'necesito',
    'o',
    'otra', 'otras', 'otro', 'otros', 'para', 'pero', 'pais', 'por', 'post', 'posts', 'publicacion',
    'publicaciones', 'puedo', 'que', 'quiero', 'recomiendame', 'relacionadas', 'relacionado',
    'relacionados',
    'sea',
    'sean',
    'sector',
    'ser',
    'si',
    'sobre',
    'solo',
    'son',
    'su',
    'sus',
    'tambien',
    'tardes',
    'tema',
    'temas',
    'ultimas',
    'ultimos',
    'un',
    'una',
    'unas',
    'unos',
    'ver',
    'y',
    'ya',
    'yo', //
  };
}

/// Cuántas publicaciones hay con un valor concreto: sirve para proponer cómo afinar.
class PostFacet {
  const PostFacet(this.valor, this.n);

  static List<PostFacet> list(Object? json) => [
    for (final e in json as List? ?? const [])
      PostFacet((e as Map)['valor'] as String, (e['n'] as num).toInt()),
  ];

  final String valor;
  final int n;
}

/// Resultados de `api.search_posts`. Las facetas solo llegan con la primera página.
class PostSearchResults {
  const PostSearchResults({
    required this.page,
    this.tipos = const [],
    this.paises = const [],
    this.sectores = const [],
  });

  factory PostSearchResults.fromJson(Map<String, dynamic> j) {
    final f = j['facetas'] as Map? ?? const {};
    return PostSearchResults(
      page: CursorPage.fromJson(j, Post.fromJson),
      tipos: PostFacet.list(f['tipos']),
      paises: PostFacet.list(f['paises']),
      sectores: PostFacet.list(f['sectores']),
    );
  }

  final CursorPage<Post> page;
  final List<PostFacet> tipos;
  final List<PostFacet> paises;
  final List<PostFacet> sectores;

  PostSearchResults append(PostSearchResults next) => PostSearchResults(
    page: CursorPage(
      // Sin repetidas: el feed puede cambiar entre una página y la siguiente.
      items: {
        for (final p in [...page.items, ...next.page.items]) p.id: p,
      }.values.toList(),
      nextCursor: next.page.nextCursor,
      total: next.page.total ?? page.total,
    ),
    tipos: tipos,
    paises: paises,
    sectores: sectores,
  );
}
