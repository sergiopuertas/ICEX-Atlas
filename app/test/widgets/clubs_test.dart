import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/app_harness.dart';
import '../helpers/fakes.dart';

Map<String, dynamic> _club({
  String? rol,
  bool aprobacion = true,
  bool pendiente = false,
  int? solicitudes,
}) => {
  'id': 'c-1',
  'nombre': 'Club de Lisboa',
  'ciudad': 'Lisboa',
  'pais': 'Portugal',
  'lat': 38.7,
  'lng': -9.1,
  'miembros_count': 4,
  'descripcion': 'Cafés y afterworks',
  'mi_rol': rol,
  'requiere_aprobacion': aprobacion,
  'solicitud_pendiente': pendiente,
  'solicitudes_count': solicitudes,
  'organizadores': [cardJson(id: 'u-7', nombre: 'Carla Ruiz')],
  'proximos_eventos': <Object>[],
};

FakeApiClient _api({Map<String, dynamic>? club}) {
  var current = club ?? _club();
  return fullDemoApi()
    ..responders.addAll({
      'list_clubs': (_) => [
        _club(rol: 'miembro'),
        {..._club(), 'id': 'c-2', 'nombre': 'Club de Oslo', 'ciudad': 'Oslo', 'pais': 'Noruega'},
      ],
      'get_club': (_) => current,
      'join_club': (_) => current = _club(pendiente: true),
      'cancel_club_request': (_) => current = _club(),
      'list_club_requests': (_) => [
        {
          'user': cardJson(id: 'u-9', nombre: 'Ana López'),
          'mensaje': 'Me mudo',
          'created_at': '2026-12-01T10:00:00Z',
        },
      ],
      'resolve_club_request': (_) => <Object>[],
      'list_club_members': (_) => [
        {'user': cardJson(id: 'u-9', nombre: 'Ana López'), 'rol': 'miembro'},
      ],
    });
}

void main() {
  testWidgets('El mapa lleva a la lista de clubes (míos arriba) y a «Crear club»', (t) async {
    await pumpApp(t, appHarness(_api()), location: '/clubs');
    expect(find.text('Mis clubes'), findsOneWidget);
    expect(find.text('Club de Oslo'), findsOneWidget);
    await t.enterText(find.byKey(const Key('clubs-search')), 'oslo');
    await settleData(t);
    expect(find.text('Club de Lisboa'), findsNothing);
    await t.tap(find.byKey(const Key('clubs-create')));
    await settleData(t);
    expect(find.byKey(const Key('club-name')), findsOneWidget, reason: '/clubs/nuevo no es un id');
  });

  testWidgets('Club con aprobación: pedir entrar con mensaje y retirar la solicitud', (t) async {
    final api = _api();
    await pumpApp(t, appHarness(api), location: '/clubs/c-1');
    expect(find.text('Solicitar unirme'), findsOneWidget);
    await t.tap(find.byKey(const Key('club-join')));
    await settleData(t);
    await t.enterText(find.byKey(const Key('club-request-message')), 'Me mudo a Lisboa');
    await t.tap(find.byKey(const Key('club-request-send')));
    await settleData(t);
    expect(api.last('join_club').params['p_mensaje'], 'Me mudo a Lisboa');
    expect(find.text('Solicitud enviada'), findsOneWidget);
    await t.tap(find.byKey(const Key('club-request-cancel')));
    await settleData(t);
    expect(api.calls.any((c) => c.name == 'cancel_club_request'), isTrue);
    expect(t.takeException(), isNull);
  });

  testWidgets('La admin ve las solicitudes y las acepta', (t) async {
    final api = _api(club: _club(rol: 'organizador', solicitudes: 1));
    await pumpApp(t, appHarness(api), location: '/clubs/c-1');
    expect(find.text('Eres admin'), findsOneWidget);
    await t.tap(find.byKey(const Key('club-requests')));
    await settleData(t);
    expect(find.text('«Me mudo»'), findsOneWidget);
    await t.tap(find.byKey(const Key('club-accept-u-9')));
    await settleData(t);
    final p = api.last('resolve_club_request').params;
    expect((p['p_user'], p['p_aceptar']), ('u-9', true));
  });
}
