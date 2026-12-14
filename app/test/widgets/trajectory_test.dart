import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/app_harness.dart';
import '../helpers/fakes.dart';

/// Mi propio perfil con un puesto en la trayectoria.
Map<String, dynamic> _myProfile(List<Map<String, dynamic>> experiences) => {
  ...cardJson(),
  'is_self': true,
  'bio': null,
  'posts_count': 0,
  'experiences': experiences,
};

void main() {
  group('Trayectoria editable desde mi perfil', () {
    late List<Map<String, dynamic>> experiences;
    late FakeApiClient api;

    setUp(() {
      experiences = [
        {'id': 'e1', 'empresa': 'Sener', 'cargo': 'Export Manager', 'desde': '2021-01-01'},
      ];
      api = fullDemoApi();
      api.responders['get_profile'] = (_) => _myProfile(experiences);
      api.responders['upsert_experience'] = (p) {
        experiences = [
          for (final e in experiences)
            if (e['id'] != p['p_id']) e,
          {
            'id': p['p_id'],
            'empresa': p['p_empresa'],
            'cargo': p['p_cargo'],
            'desde': p['p_desde'],
            'hasta': p['p_hasta'],
          },
        ];
        return _myProfile(experiences);
      };
      api.responders['delete_experience'] = (p) {
        experiences = [
          for (final e in experiences)
            if (e['id'] != p['p_id']) e,
        ];
        return null;
      };
    });

    testWidgets('tocar un puesto lo abre para editarlo y se guarda', (t) async {
      await pumpApp(t, appHarness(api), location: '/perfil/ana');
      expect(find.text('Export Manager'), findsOneWidget);
      await t.tap(find.text('Export Manager'));
      await t.pumpAndSettle();
      expect(find.text('Editar experiencia'), findsOneWidget);
      await t.enterText(find.byKey(const Key('exp-cargo')), 'Directora de Exportación');
      await t.tap(find.byKey(const Key('exp-save')));
      await settleData(t);
      expect(api.last('upsert_experience').params['p_id'], 'e1');
      expect(api.last('upsert_experience').params['p_cargo'], 'Directora de Exportación');
      expect(find.text('Directora de Exportación'), findsOneWidget);
      expect(find.text('Export Manager'), findsNothing);
    });

    testWidgets('añadir un puesto nuevo desde el perfil', (t) async {
      await pumpApp(t, appHarness(api), location: '/perfil/ana');
      await t.tap(find.byKey(const Key('profile-exp-add')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('exp-cargo')), 'Consejera Comercial');
      await t.enterText(find.byKey(const Key('exp-empresa')), 'ICEX');
      await t.pump();
      await t.tap(find.byKey(const Key('exp-save')));
      await settleData(t);
      expect(api.last('upsert_experience').params['p_id'], isNot('e1'));
      expect(find.text('Consejera Comercial'), findsOneWidget);
      expect(find.text('Export Manager'), findsOneWidget);
    });

    testWidgets('eliminar un puesto desde su editor', (t) async {
      await pumpApp(t, appHarness(api), location: '/perfil/ana');
      await t.tap(find.text('Export Manager'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('exp-delete')));
      await settleData(t);
      expect(api.last('delete_experience').params['p_id'], 'e1');
      expect(find.text('Export Manager'), findsNothing);
    });

    testWidgets('en el perfil de otra persona la trayectoria no se edita', (t) async {
      await pumpApp(t, appHarness(fullDemoApi()), location: '/perfil/javier');
      expect(find.text('Export Manager'), findsOneWidget);
      expect(find.byKey(const Key('profile-exp-add')), findsNothing);
      await t.tap(find.text('Export Manager'));
      await t.pumpAndSettle();
      expect(find.text('Editar experiencia'), findsNothing);
    });

    testWidgets('en «Editar perfil» cada puesto tiene su botón de editar', (t) async {
      api.responders['me'] = (_) => {...meJson(), 'profile': _myProfile(experiences)};
      await pumpApp(t, appHarness(api), location: '/perfil/editar');
      await settleData(t);
      await t.scrollUntilVisible(
        find.byKey(const Key('exp-edit-e1')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await t.tap(find.byKey(const Key('exp-edit-e1')));
      await t.pumpAndSettle();
      expect(find.text('Editar experiencia'), findsOneWidget);
      expect(find.byKey(const Key('exp-delete')), findsOneWidget);
    });
  });
}
