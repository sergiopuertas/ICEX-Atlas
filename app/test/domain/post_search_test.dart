import 'package:flutter_test/flutter_test.dart';
import 'package:icex_atlas/features/feed/domain/post.dart';
import 'package:icex_atlas/features/orientador/domain/post_search.dart';

void main() {
  group('PostSearch.parse', () {
    test('reconoce tipo, sector, país y fecha, y no deja texto suelto', () {
      final s = PostSearch.parse('Hola, busco ofertas de energía en México de este mes');
      expect(s.tipo, PostTipo.oportunidadLaboral);
      expect(s.sector, 'Energía');
      expect(s.pais, 'México');
      expect(s.dias, 30);
      expect(s.textos, isEmpty);
    });

    test('lo que no es un filtro queda como texto, tal como se escribió', () {
      final s = PostSearch.parse('Quiero preparar la Fase II');
      expect(s.textos, ['preparar Fase II']);
      expect(s.tipo, isNull);
    });

    for (final (text, country) in [
      ('eventos en EE. UU.', 'EE. UU.'),
      ('eventos en EEUU', 'EE. UU.'),
      ('eventos en Estados Unidos', 'EE. UU.'),
      ('algo en Corea del Sur', 'Corea del Sur'),
      ('vivir en emiratos árabes unidos', 'EAU'),
      ('PAISES BAJOS', 'Países Bajos'),
    ]) {
      test('«$text» → $country', () => expect(PostSearch.parse(text).pais, country));
    }

    test('solo reconoce palabras completas', () {
      final s = PostSearch.parse('indiana chilena');
      expect(s.pais, isNull);
      expect(s.textos, ['indiana chilena']);
    });

    test('un país fuera del catálogo se busca como texto', () {
      expect(PostSearch.parse('ofertas en Portugal').textos, ['Portugal']);
    });

    test('un saludo no es una búsqueda', () {
      expect(PostSearch.parse('Hola, ¿me ayudas?').isEmpty, isTrue);
      expect(PostSearch.parse('¡Hola!').isEmpty, isTrue);
      expect(PostSearch.parse('  ').isEmpty, isTrue);
    });
  });

  group('PostSearch.refine', () {
    test('suma palabras y sustituye el filtro que se repite', () {
      final s = PostSearch.parse('prácticas en México')
          .refine(PostSearch.parse('mejor en Alemania'))
          .refine(PostSearch.parse('ingeniería'))
          .refine(PostSearch.parse('ingeniería'));
      expect(s.textos, ['prácticas', 'ingeniería']);
      expect(s.pais, 'Alemania');
    });

    test('se queda con los últimos textos al pasar del límite de la API', () {
      var s = const PostSearch();
      for (var i = 0; i < 10; i++) {
        s = s.refine(PostSearch(textos: ['t$i']));
      }
      expect(s.textos, hasLength(PostSearch.maxTextos));
      expect(s.textos.last, 't9');
    });
  });

  test('copyWith permite quitar un filtro', () {
    const s = PostSearch(pais: 'México', sector: 'Energía');
    expect(s.copyWith(pais: () => null).toParams(), {
      'p_textos': <String>[],
      'p_tipo': null,
      'p_pais': null,
      'p_sector': 'Energía',
      'p_dias': null,
    });
  });
}
