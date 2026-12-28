import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icex_atlas/features/feed/data/feed_repository.dart';
import 'package:icex_atlas/features/feed/domain/post.dart';
import 'package:icex_atlas/features/feed/presentation/post_card.dart';
import 'package:icex_atlas/l10n/app_localizations.dart';

import '../helpers/fakes.dart';

Map<String, dynamic> _event({
  bool inscrito = false,
  int inscritos = 3,
  int? plazas = 10,
  String tipo = 'evento',
  Duration inDays = const Duration(days: 5),
}) => {
  ...postJson(id: 'e-1', tipo: tipo),
  'titulo': 'Cena de otoño',
  'fecha_inicio': DateTime.now().add(inDays).toUtc().toIso8601String(),
  'lugar': 'Madrid',
  'plazas': plazas,
  'inscripcion': true,
  'inscritos_count': inscritos,
  'inscrito': inscrito,
  'media_despues': <String>[],
};

Widget _wrap(Widget child) => MaterialApp(
  locale: const Locale('es'),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  home: Scaffold(body: child),
);

void main() {
  test('Post.fromJson lee fecha, lugar, plazas e inscripción', () {
    final p = Post.fromJson(_event(inscritos: 10));
    expect(p.tipo.isActivity, isTrue);
    expect(p.lugar, 'Madrid');
    expect(p.plazasLibres, 0);
    expect(p.completo, isTrue);
    expect(p.copyWith(inscrito: true).lugar, 'Madrid', reason: 'copyWith conserva los campos');
  });

  test('FeedRepository: crear evento, apuntarse e inscritos', () async {
    final api = FakeApiClient({
      'create_post': (p) => _event(),
      'signup_post': (_) => _event(inscrito: true, inscritos: 4),
      'cancel_post_signup': (_) => _event(),
      'get_post_signups_page': (_) => {
        'items': [cardJson(id: 'u-9')],
      },
      'set_post_after_media': (p) => {..._event(), 'media_despues': p['p_media']},
    });
    final repo = FeedRepository(api);
    final when = DateTime.utc(2027, 1, 20, 19);
    await repo.create(
      id: 'e-1',
      texto: 'Cena',
      tipo: PostTipo.evento,
      activity: (
        titulo: 'Cena de otoño',
        fechaInicio: when,
        lugar: 'Madrid',
        plazas: 10,
        inscripcion: true,
      ),
    );
    final params = api.last('create_post').params;
    expect(params['p_titulo'], 'Cena de otoño');
    expect(params['p_fecha_inicio'], when.toIso8601String());
    expect(params['p_plazas'], 10);
    expect(params['p_inscripcion'], isTrue);
    expect((await repo.signup('e-1')).inscrito, isTrue);
    expect((await repo.cancelSignup('e-1')).inscrito, isFalse);
    expect((await repo.signups('e-1')).items.single.userId, 'u-9');
    expect((await repo.setAfterMedia('e-1', ['u-1/a.jpg'])).mediaDespues, ['u-1/a.jpg']);
  });

  testWidgets('Panel: «Me apunto» para quien no se ha apuntado', (t) async {
    var taps = 0;
    await t.pumpWidget(
      _wrap(ActivityPanel(post: Post.fromJson(_event()), isOwn: false, onSignup: () => taps++)),
    );
    expect(find.text('Madrid'), findsOneWidget);
    expect(find.text('Quedan 7 plazas de 10'), findsOneWidget);
    await t.tap(find.byKey(const Key('activity-signup')));
    expect(taps, 1);
  });

  testWidgets('Panel: apuntada → «Ya no voy»; completo → deshabilitado', (t) async {
    await t.pumpWidget(
      _wrap(
        ActivityPanel(post: Post.fromJson(_event(inscrito: true)), isOwn: false, onSignup: () {}),
      ),
    );
    expect(find.text('Te has apuntado'), findsOneWidget);
    expect(find.byKey(const Key('activity-cancel')), findsOneWidget);

    await t.pumpWidget(
      _wrap(
        ActivityPanel(post: Post.fromJson(_event(inscritos: 10)), isOwn: false, onSignup: () {}),
      ),
    );
    final b = t.widget<ButtonStyleButton>(find.byKey(const Key('activity-signup')));
    expect(b.onPressed, isNull);
    expect(find.text('Completo'), findsOneWidget);
  });

  testWidgets('Panel: quien publica ve «Ver inscritos»; las ofertas dicen «Me interesa»', (
    t,
  ) async {
    await t.pumpWidget(
      _wrap(ActivityPanel(post: Post.fromJson(_event()), isOwn: true, onShowSignups: () {})),
    );
    expect(find.text('Ver inscritos (3)'), findsOneWidget);
    await t.pumpWidget(
      _wrap(
        ActivityPanel(
          post: Post.fromJson(_event(tipo: 'oportunidad_laboral', plazas: null)),
          isOwn: false,
          onSignup: () {},
        ),
      ),
    );
    expect(find.text('Me interesa'), findsOneWidget);
    expect(find.text('3 personas apuntadas'), findsOneWidget);
  });
}
