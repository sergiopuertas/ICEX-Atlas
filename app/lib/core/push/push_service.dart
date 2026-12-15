import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:icex_atlas/core/auth/session_controller.dart';
import 'package:icex_atlas/core/providers.dart';
import 'package:icex_atlas/core/router/app_router.dart';

/// Registro del token FCM (APNs vía FCM en iOS) y navegación al tocar una notificación.
/// Si Firebase no está configurado (desarrollo local), no hace nada.
///
/// Se registra el **token de registro de FCM** (`getToken` y `onTokenRefresh`), que es el
/// destino que usa `push-dispatcher` (`message.token` de la API HTTP v1). La API nueva de
/// firebase_messaging 17 (`register()` y `onRegistered`) entrega el ID de instalación (FID),
/// y FCM responde `UNREGISTERED` al enviar a un FID en Android: el servidor lo daba por
/// caducado y lo borraba, y no llegaba ningún aviso. Ver D-042 en `docs/decisiones.md`.
class PushService {
  PushService(this._ref);

  final Ref _ref;
  final _subs = <StreamSubscription<Object?>>[];
  String? _token;

  Future<void> start() async {
    if (Firebase.apps.isEmpty) return;
    final fm = FirebaseMessaging.instance;
    final perm = await fm.requestPermission();
    if (perm.authorizationStatus == AuthorizationStatus.denied) return;
    _subs
      // ignore: deprecated_member_use (FID sin soporte fiable en Android; ver arriba)
      ..add(fm.onTokenRefresh.listen((t) => unawaited(_register(t))))
      ..add(FirebaseMessaging.onMessageOpenedApp.listen(_open));
    await _register(await _initialToken(fm));
    final initial = await fm.getInitialMessage();
    if (initial != null) _open(initial);
  }

  /// En iOS el token de FCM necesita antes el de APNs, que llega unos segundos después de
  /// pedir permiso: sin esperar, `getToken` falla y no se registraba nada hasta reabrir.
  Future<String?> _initialToken(FirebaseMessaging fm) async {
    if (Platform.isIOS) {
      for (var i = 0; i < 10 && await fm.getAPNSToken() == null; i++) {
        await Future<void>.delayed(const Duration(seconds: 1));
      }
    }
    try {
      // ignore: deprecated_member_use (ver la documentación de la clase)
      return await fm.getToken();
    } on Object {
      return null; // sin red o sin APNs: onTokenRefresh lo entregará después
    }
  }

  Future<void> stop() async {
    for (final s in _subs) {
      await s.cancel();
    }
    final t = _token;
    if (t != null) {
      try {
        await _ref.read(notificationsRepositoryProvider).unregisterPushToken(t);
      } on Object {
        // sesión ya cerrada
      }
    }
  }

  Future<void> _register(String? token) async {
    if (token == null || token == _token) return;
    _token = token;
    await _ref
        .read(notificationsRepositoryProvider)
        .registerPushToken(token, platform: Platform.isIOS ? 'ios' : 'android');
  }

  void _open(RemoteMessage m) {
    final route = m.data['route'];
    if (route is String && route.startsWith('/')) {
      unawaited(_ref.read(appRouterProvider).push<void>(route));
    }
  }
}

final pushServiceProvider = Provider<PushService?>((ref) {
  if (ref.watch(sessionUserIdProvider) == null) return null;
  final s = PushService(ref);
  unawaited(s.start());
  ref.onDispose(() => unawaited(s.stop()));
  return s;
});
