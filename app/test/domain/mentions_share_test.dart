import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:icex_atlas/core/share/deep_links.dart';
import 'package:icex_atlas/core/share/share_links.dart';
import 'package:icex_atlas/features/feed/domain/mentions.dart';
import 'package:icex_atlas/features/profiles/domain/profile.dart';

const _ana = '01900000-0000-7000-8000-0000000000a1';
const _club = '01900000-0000-7000-8000-0000000000c1';

void main() {
  group('Menciones', () {
    test('el texto del servidor se parte en texto y menciones', () {
      final pieces = parseMentions('Gracias @[Ana Ortega](u:$_ana) y @[Club Lima](c:$_club)!');
      expect(pieces, hasLength(5));
      final ana = (pieces[1] as MentionPiece).mention;
      expect((ana.kind, ana.id, ana.nombre), (MentionKind.socio, _ana, 'Ana Ortega'));
      expect((pieces[3] as MentionPiece).mention.kind, MentionKind.club);
      expect((pieces.last as PlainPiece).text, '!');
    });

    test('marcado mal formado se queda como texto', () {
      expect(hasMentions('@[Ana](u:no-es-un-id)'), isFalse);
      expect(parseMentions('hola @Ana').single, isA<PlainPiece>());
    });

    test('plainText quita el marcado (copiar, compartir)', () {
      expect(plainText('Hola @[Ana Ortega](u:$_ana).'), 'Hola @Ana Ortega.');
    });

    test('encode convierte solo los nombres que siguen enteros en el texto', () {
      final d = MentionDraft()
        ..add(const Mention(kind: MentionKind.socio, id: _ana, nombre: 'Ana'))
        ..add(const Mention(kind: MentionKind.socio, id: _club, nombre: 'Ana Ortega'));
      expect(
        d.encode('@Ana Ortega y @Ana, pero no @Anabel'),
        '@[Ana Ortega](u:$_club) y @[Ana](u:$_ana), pero no @Anabel',
      );
      d.prune('ya no menciono a nadie');
      expect(d.mentions, isEmpty);
    });

    test('el nombre no rompe el marcado aunque lleve corchetes', () {
      const m = Mention(kind: MentionKind.club, id: _club, nombre: 'Club [Lima]');
      expect(m.markup, '@[Club Lima](c:$_club)');
    });

    test('consulta activa tras la @', () {
      expect(activeMentionQuery('Hola @Jav', 9), (start: 5, query: 'Jav'));
      expect(activeMentionQuery('Hola @', 6), (start: 5, query: ''));
      expect(activeMentionQuery('correo@dominio', 14), isNull, reason: 'una @ dentro de palabra');
      expect(activeMentionQuery('Hola @Ana\nvale', 14), isNull);
      expect(activeMentionQuery('sin arroba', 5), isNull);
    });
  });

  group('Enlaces para compartir', () {
    const links = ShareLinks('https://atlas.example.org');

    test('enlaces públicos de publicación, club y perfil', () {
      expect(links.post('p1').toString(), 'https://atlas.example.org/p/p1');
      expect(links.club('c1').toString(), 'https://atlas.example.org/c/c1');
      expect(links.profile('ana-ortega').toString(), 'https://atlas.example.org/u/ana-ortega');
    });

    test('enlace entrante → ruta interna (web y esquema propio)', () {
      expect(
        links.internalRoute(Uri.parse('https://atlas.example.org/p/abc-123')),
        '/post/abc-123',
      );
      expect(
        links.internalRoute(Uri.parse('https://atlas.example.org/c/abc-123/')),
        '/clubs/abc-123',
      );
      expect(
        links.internalRoute(Uri.parse('es.icexalumni.atlas://atlas/u/ana-ortega')),
        '/perfil/ana-ortega',
      );
      expect(links.internalRoute(Uri.parse('es.icexalumni.atlas://login-callback?code=x')), isNull);
      expect(links.internalRoute(Uri.parse('https://otro.example.org/p/abc')), isNull);
      expect(links.internalRoute(Uri.parse('https://atlas.example.org/p/../../x')), isNull);
    });

    test('sin sesión, el enlace espera y se abre al entrar', () async {
      final opened = <String>[];
      var signedIn = false;
      final incoming = StreamController<Uri>();
      final d = DeepLinks(
        links: links,
        open: opened.add,
        signedIn: () => signedIn,
        incoming: incoming.stream,
      );
      incoming.add(Uri.parse('https://atlas.example.org/p/abc'));
      await Future<void>.delayed(Duration.zero);
      expect(opened, isEmpty);
      expect(d.pending, '/post/abc');
      signedIn = true;
      d.onSignedIn();
      expect(opened, ['/post/abc']);
      // El mismo enlace repetido enseguida (inicial + stream) no abre dos pantallas.
      d.handle(Uri.parse('https://atlas.example.org/p/abc'));
      expect(opened, hasLength(1));
      d.handle(Uri.parse('https://atlas.example.org/c/club-1'));
      expect(opened.last, '/clubs/club-1');
      await d.dispose();
      await incoming.close();
    });
  });

  group('Datos de contacto', () {
    test('validación igual que en la base de datos; vacío borra', () {
      expect(ContactValidators.email('ana@example.org'), isTrue);
      expect(ContactValidators.email('ana@'), isFalse);
      expect(ContactValidators.email(''), isTrue);
      expect(ContactValidators.phone('+34 600 00 00 00'), isTrue);
      expect(ContactValidators.phone('llámame'), isFalse);
      expect(ContactValidators.linkedin('linkedin.com/in/ana'), isTrue);
      expect(ContactValidators.linkedin('https://es.linkedin.com/in/ana'), isTrue);
      expect(ContactValidators.linkedin('https://twitter.com/ana'), isFalse);
      expect(ContactValidators.web('ana.es'), isTrue);
      expect(ContactValidators.web('no es web'), isFalse);
    });

    test('privacidad por defecto: email y teléfono para seguidores', () {
      expect(ContactInfo.defaultVisibility('telefono'), Visibilidad.seguidores);
      expect(ContactInfo.defaultVisibility('linkedin'), Visibilidad.socios);
    });
  });
}
