import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icex_atlas/core/auth/auth_errors.dart';
import 'package:icex_atlas/core/auth/auth_gateway.dart';
import 'package:icex_atlas/core/config/app_env.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthApiException;

import '../helpers/app_harness.dart';
import '../helpers/fakes.dart';

void main() {
  group('Beta de invitados: configuración', () {
    test('AUTH_MODE=guest activa la entrada sin cuenta fuera de producción', () {
      expect(guestEnv.guestAuth, isTrue);
      expect(guestEnv.passwordAuth, isFalse);
    });

    test('un build de producción nunca entra sin cuenta, aunque pida AUTH_MODE=guest', () {
      const prod = AppEnv(
        supabaseUrl: 'https://x',
        supabaseAnonKey: 'k',
        oidcProvider: 'custom:icex-alumni',
        authRedirect: 'x://y',
        environment: 'production',
        authMode: 'guest',
      );
      expect(prod.guestAuth, isFalse);
    });

    test('el backend cerrado a invitados se traduce a un código propio', () {
      expect(
        authErrorCode(
          const AuthApiException(
            'Anonymous sign-ins are disabled',
            code: 'anonymous_provider_disabled',
          ),
        ),
        AuthErrorCode.guestClosed,
      );
      expect(
        authErrorCode(const AuthApiException('guest_access_closed', statusCode: '403')),
        AuthErrorCode.guestClosed,
      );
    });
  });

  group('Beta de invitados: portada', () {
    testWidgets('solo pide el nombre: sin correo, contraseña ni botón de ICEX Alumni', (t) async {
      await pumpApp(t, appHarness(fullDemoApi(), auth: FakeAuthGateway(), env: guestEnv));
      expect(find.byKey(const Key('guest-name')), findsOneWidget);
      expect(find.byKey(const Key('guest-enter')), findsOneWidget);
      expect(find.byKey(const Key('login-button')), findsNothing);
      expect(find.byKey(const Key('beta-signup')), findsNothing);
      expect(find.byKey(const Key('auth-password')), findsNothing);
      expect(find.text('BETA'), findsOneWidget);
    });

    testWidgets('exige un nombre antes de entrar', (t) async {
      final auth = FakeAuthGateway();
      await pumpApp(t, appHarness(fullDemoApi(), auth: auth, env: guestEnv));
      await t.enterText(find.byKey(const Key('guest-name')), ' a ');
      await t.ensureVisible(find.byKey(const Key('guest-enter')));
      await t.tap(find.byKey(const Key('guest-enter')));
      await settleData(t);
      expect(find.text('Escribe al menos 2 caracteres'), findsOneWidget);
      expect(auth.lastGuestName, isNull);
    });

    testWidgets('con un nombre entra directamente en la app', (t) async {
      final auth = FakeAuthGateway();
      auth.onGuestSignIn = (_) async {
        auth
          ..currentUserId = 'u-1'
          ..emit(const AuthSignedIn('u-1'));
      };
      await pumpApp(t, appHarness(fullDemoApi(), auth: auth, env: guestEnv));
      await t.enterText(find.byKey(const Key('guest-name')), '  Marta Prueba ');
      await t.ensureVisible(find.byKey(const Key('guest-enter')));
      await t.tap(find.byKey(const Key('guest-enter')));
      await settleData(t);
      expect(auth.lastGuestName, 'Marta Prueba');
      expect(find.byKey(const Key('guest-enter')), findsNothing, reason: 'ya dentro de la app');
    });

    testWidgets('beta cerrada en el servidor → mensaje claro', (t) async {
      final auth = FakeAuthGateway()
        ..onGuestSignIn = (_) => throw const AuthApiException(
          'Anonymous sign-ins are disabled',
          code: 'anonymous_provider_disabled',
        );
      await pumpApp(t, appHarness(fullDemoApi(), auth: auth, env: guestEnv));
      await t.enterText(find.byKey(const Key('guest-name')), 'Marta');
      await t.ensureVisible(find.byKey(const Key('guest-enter')));
      await t.tap(find.byKey(const Key('guest-enter')));
      await settleData(t);
      expect(find.text('La beta de prueba no está abierta en este momento.'), findsOneWidget);
    });
  });

  group('Beta de invitados: cerrar sesión', () {
    testWidgets('avisa de que el perfil no se puede recuperar; cancelar no sale', (t) async {
      final auth = FakeAuthGateway(currentUserId: 'u-1');
      await pumpApp(
        t,
        appHarness(fullDemoApi(), auth: auth, env: guestEnv),
        location: '/ajustes',
      );
      await t.ensureVisible(find.byKey(const Key('sign-out')));
      await t.tap(find.byKey(const Key('sign-out')));
      await settleData(t);
      expect(find.text('¿Salir de la beta?'), findsOneWidget);
      await t.tap(find.text('Cancelar'));
      await settleData(t);
      expect(auth.signOutCalls, 0);

      await t.tap(find.byKey(const Key('sign-out')));
      await settleData(t);
      await t.tap(find.byKey(const Key('guest-sign-out-confirm')));
      await settleData(t);
      expect(auth.signOutCalls, 1);
    });
  });
}
